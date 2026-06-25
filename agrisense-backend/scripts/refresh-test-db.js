const { randomBytes, scryptSync } = require("node:crypto");
const { Client } = require("pg");

const client = new Client({
  host: process.env.DB_HOST || "localhost",
  port: Number(process.env.DB_PORT || 5432),
  user: process.env.DB_USERNAME || "postgres",
  password: process.env.DB_PASSWORD || "01102003",
  database: process.env.DB_DATABASE || "AgriSense",
});

function hashPassword(password) {
  const salt = randomBytes(16).toString("hex");
  const hash = scryptSync(password, salt, 64).toString("hex");
  return `scrypt$${salt}$${hash}`;
}

function polygon(points) {
  return JSON.stringify({ type: "Polygon", coordinates: [points] });
}

async function ids(query, params = []) {
  const { rows } = await client.query(query, params);
  return rows.map((row) => Number(Object.values(row)[0]));
}

async function getOrCreateCulture(nom, variete) {
  const existing = await client.query(
    "SELECT id_culture FROM culture WHERE LOWER(nom_culture)=LOWER($1) AND LOWER(COALESCE(variete,''))=LOWER($2) ORDER BY id_culture LIMIT 1",
    [nom, variete || ""],
  );
  if (existing.rows[0]) return Number(existing.rows[0].id_culture);
  const created = await client.query(
    "INSERT INTO culture (nom_culture, variete) VALUES ($1,$2) RETURNING id_culture",
    [nom, variete],
  );
  return Number(created.rows[0].id_culture);
}

async function getOrCreateItineraire(nom, duree) {
  const existing = await client.query(
    "SELECT id_itineraire FROM itineraire_cultural WHERE LOWER(nom_itineraire)=LOWER($1) ORDER BY id_itineraire LIMIT 1",
    [nom],
  );
  if (existing.rows[0]) return Number(existing.rows[0].id_itineraire);
  const created = await client.query(
    "INSERT INTO itineraire_cultural (nom_itineraire, duree_totale) VALUES ($1,$2) RETURNING id_itineraire",
    [nom, duree],
  );
  return Number(created.rows[0].id_itineraire);
}

async function createStock({
  idExploitation,
  category,
  quantity,
  unit,
  threshold,
  lot,
  expiration,
  name,
  typeDetail,
  unitPrice,
  supplier,
  extra = {},
}) {
  const stock = await client.query(
    `INSERT INTO stock
     (id_exploitation,type_stock_intrant,quantite_stock,mouvement_stock,seuil_alerte,unite,lot,date_expiration)
     VALUES ($1,$2,$3,'entree',$4,$5,$6,$7)
     RETURNING id_stock`,
    [idExploitation, category, quantity, threshold, unit, lot, expiration],
  );
  const idStock = Number(stock.rows[0].id_stock);
  let idIntrant = null;

  if (category === "fertilisant") {
    const row = await client.query(
      `INSERT INTO fertilisant
       (id_stock,nom_fertilisant,type_fertilisant,prix_unitaire,composition,marque,unite)
       VALUES ($1,$2,$3,$4,$5,$6,$7)
       RETURNING id_fertilisant`,
      [
        idStock,
        name,
        typeDetail,
        unitPrice,
        extra.composition || null,
        extra.marque || null,
        unit,
      ],
    );
    idIntrant = Number(row.rows[0].id_fertilisant);
  } else if (category === "produit_phyto") {
    const row = await client.query(
      `INSERT INTO produit_phytosanitaire
       (id_stock,nom_produit,type_produit,dose_conseillee,prix_unitaire,matiere_active,marque,unite)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
       RETURNING id_produit_phyto`,
      [
        idStock,
        name,
        typeDetail,
        extra.dose || null,
        unitPrice,
        extra.matiere_active || null,
        extra.marque || null,
        unit,
      ],
    );
    idIntrant = Number(row.rows[0].id_produit_phyto);
  } else {
    const row = await client.query(
      `INSERT INTO semence
       (id_stock,nom_semence,type_semence,prix_unitaire,variete,culture_associee,unite)
       VALUES ($1,$2,$3,$4,$5,$6,$7)
       RETURNING id_semence`,
      [
        idStock,
        name,
        typeDetail,
        unitPrice,
        extra.variete || null,
        extra.culture_associee || null,
        unit,
      ],
    );
    idIntrant = Number(row.rows[0].id_semence);
  }

  await client.query(
    `INSERT INTO mouvement_stock_intrant
     (id_exploitation,id_stock,type_intrant,id_semence,id_fertilisant,id_produit_phyto,
      nom_intrant,type_mouvement,date_mouvement,quantite,unite,prix_unitaire,fournisseur,
      source_module,note,lot,date_expiration)
     VALUES ($1,$2,$3,$4,$5,$6,$7,'entree',CURRENT_DATE,$8,$9,$10,$11,
      'stock','Stock initial de démonstration',$12,$13)`,
    [
      idExploitation,
      idStock,
      category,
      category === "semence" ? idIntrant : null,
      category === "fertilisant" ? idIntrant : null,
      category === "produit_phyto" ? idIntrant : null,
      name,
      quantity,
      unit,
      unitPrice,
      supplier,
      lot,
      expiration,
    ],
  );

  return { idStock, idIntrant };
}

async function deleteExistingDemoData(idExploitant) {
  const exploitationIds = await ids(
    "SELECT id_exploitation FROM exploitation WHERE id_exploitant=$1",
    [idExploitant],
  );
  if (!exploitationIds.length) return;

  const parcelIds = await ids(
    "SELECT id_parcelle FROM parcelle WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
  const opIds = parcelIds.length
    ? await ids(
        "SELECT id_operation FROM operation_agricole WHERE id_parcelle = ANY($1::int[])",
        [parcelIds],
      )
    : [];
  const pcIds = parcelIds.length
    ? await ids(
        "SELECT id_parcelle_culture FROM parcelle_culture WHERE id_parcelle = ANY($1::int[])",
        [parcelIds],
      )
    : [];

  if (opIds.length) {
    await client.query(
      "DELETE FROM operation_main_oeuvre WHERE id_operation = ANY($1::int[])",
      [opIds],
    );
    await client.query(
      "DELETE FROM operation_intrant WHERE id_operation = ANY($1::int[])",
      [opIds],
    );
    await client.query(
      "DELETE FROM operation_equipement WHERE id_operation = ANY($1::int[])",
      [opIds],
    );
    await client.query(
      "DELETE FROM operation_agricole WHERE id_operation = ANY($1::int[])",
      [opIds],
    );
  }

  if (pcIds.length) {
    await client.query(
      "DELETE FROM plan_operatoire WHERE id_parcelle_culture = ANY($1::int[])",
      [pcIds],
    );
  }
  if (parcelIds.length) {
    await client.query(
      "DELETE FROM parcelle_culture WHERE id_parcelle = ANY($1::int[])",
      [parcelIds],
    );
    await client.query(
      "DELETE FROM parcelle WHERE id_parcelle = ANY($1::int[])",
      [parcelIds],
    );
  }

  await client.query(
    "DELETE FROM operation_main_oeuvre WHERE cin IN (SELECT cin FROM main_oeuvre WHERE id_exploitation = ANY($1::int[]))",
    [exploitationIds],
  );
  await client.query(
    "DELETE FROM main_oeuvre WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
  await client.query(
    "DELETE FROM meteo_prevision WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
  await client.query("DELETE FROM meteo WHERE id_exploitation = ANY($1::int[])", [
    exploitationIds,
  ]);

  const stockIds = await ids(
    "SELECT id_stock FROM stock WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
  if (stockIds.length) {
    await client.query(
      "DELETE FROM mouvement_stock_intrant WHERE id_stock = ANY($1::int[])",
      [stockIds],
    );
    await client.query("DELETE FROM fertilisant WHERE id_stock = ANY($1::int[])", [
      stockIds,
    ]);
    await client.query(
      "DELETE FROM produit_phytosanitaire WHERE id_stock = ANY($1::int[])",
      [stockIds],
    );
    await client.query("DELETE FROM semence WHERE id_stock = ANY($1::int[])", [
      stockIds,
    ]);
    await client.query("DELETE FROM stock WHERE id_stock = ANY($1::int[])", [
      stockIds,
    ]);
  }

  await client.query(
    "DELETE FROM exploitation WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
}

async function cleanupOrphans() {
  await client.query(
    "DELETE FROM operation_main_oeuvre omo WHERE NOT EXISTS (SELECT 1 FROM operation_agricole oa WHERE oa.id_operation=omo.id_operation)",
  );
  await client.query(
    "DELETE FROM operation_agricole oa WHERE NOT EXISTS (SELECT 1 FROM parcelle p WHERE p.id_parcelle=oa.id_parcelle)",
  );
  await client.query(
    "DELETE FROM parcelle_culture pc WHERE NOT EXISTS (SELECT 1 FROM parcelle p WHERE p.id_parcelle=pc.id_parcelle)",
  );
  await client.query(
    "DELETE FROM parcelle p WHERE NOT EXISTS (SELECT 1 FROM exploitation e WHERE e.id_exploitation=p.id_exploitation)",
  );
  await client.query(
    "DELETE FROM exploitation e WHERE NOT EXISTS (SELECT 1 FROM exploitant ex WHERE ex.id_exploitant=e.id_exploitant)",
  );
  await client.query(
    "UPDATE main_oeuvre SET type_main_oeuvre='occasionnel_individuel' WHERE type_main_oeuvre='occasionnel'",
  );
  await client.query("UPDATE main_oeuvre SET actif=true WHERE actif IS NULL");
}

async function main() {
  await client.connect();
  await client.query("BEGIN");
  try {
    const email = process.env.DEMO_EMAIL || "test.agrisense@agrisense.test";
    const password = process.env.DEMO_PASSWORD || "Test1234";
    const firstName = process.env.DEMO_FIRST_NAME || "AgriSense";
    const lastName = process.env.DEMO_LAST_NAME || "Testeur";
    const phone = process.env.DEMO_PHONE || "+212612345678";
    const code = (process.env.DEMO_CODE || email.split("@")[0] || "TEST")
      .toUpperCase()
      .replace(/[^A-Z0-9]+/g, "-")
      .replace(/^-|-$/g, "")
      .slice(0, 18);
    const cinPermanent = `${code}-PERM-001`;
    const cinOccasionnel = `${code}-OCC-001`;
    const cinEquipe = `${code}-EQUIPE-001`;
    const cinPrestataire = `${code}-PREST-001`;
    const existingUser = await client.query(
      "SELECT id_exploitant FROM exploitant WHERE LOWER(email)=LOWER($1)",
      [email],
    );

    let idExploitant;
    if (existingUser.rows[0]) {
      idExploitant = Number(existingUser.rows[0].id_exploitant);
      await client.query(
        `UPDATE exploitant
         SET nom=$1, prenom=$2, mot_de_passe=$3, telephone=$4, adresse=$5
         WHERE id_exploitant=$6`,
        [
          lastName,
          firstName,
          hashPassword(password),
          phone,
          "Meknès - Sidi Slimane Moul Al Kifane",
          idExploitant,
        ],
      );
    } else {
      const created = await client.query(
        `INSERT INTO exploitant (nom,prenom,email,mot_de_passe,telephone,adresse)
         VALUES ($1,$2,$3,$4,$5,$6)
         RETURNING id_exploitant`,
        [
          lastName,
          firstName,
          email,
          hashPassword(password),
          phone,
          "Meknès - Sidi Slimane Moul Al Kifane",
        ],
      );
      idExploitant = Number(created.rows[0].id_exploitant);
    }

    await deleteExistingDemoData(idExploitant);

    const exploitation = await client.query(
      `INSERT INTO exploitation
       (id_exploitant,nom_exploitation,superficie_exp,longitude,latitude,nombre_parcelle)
       VALUES ($1,$2,$3,$4,$5,$6)
       RETURNING id_exploitation`,
      [
        idExploitant,
        "Ferme test - Sidi Slimane Moul Al Kifane",
        5.82,
        -5.55835,
        33.89515,
        3,
      ],
    );
    const idExploitation = Number(exploitation.rows[0].id_exploitation);

    const cultureOignon = await getOrCreateCulture("Oignon", "Jaune de Valence");
    const culturePdt = await getOrCreateCulture("Pomme de terre", "Désirée");
    const cultureTomate = await getOrCreateCulture("Tomate", "Roma VF");
    const itinOignon = await getOrCreateItineraire(
      "Itinéraire oignon plein champ",
      150,
    );
    const itinPdt = await getOrCreateItineraire(
      "Itinéraire pomme de terre saison",
      120,
    );
    const itinTomate = await getOrCreateItineraire(
      "Itinéraire tomate plein champ",
      130,
    );

    const parcels = [
      {
        name: "Parcelle Nord - Oignon",
        area: 2.12,
        soil: "limono-argileux",
        irrigation: "Goutte-à-goutte",
        culture: cultureOignon,
        itin: itinOignon,
        previous: "Céréales",
        poly: polygon([
          [-5.5623, 33.8981],
          [-5.5582, 33.8992],
          [-5.5569, 33.8966],
          [-5.5607, 33.8957],
          [-5.5623, 33.8981],
        ]),
      },
      {
        name: "Parcelle Est - Pomme de terre",
        area: 1.76,
        soil: "argileux",
        irrigation: "Aspersion",
        culture: culturePdt,
        itin: itinPdt,
        previous: "Légumineuses",
        poly: polygon([
          [-5.5551, 33.8964],
          [-5.5518, 33.8972],
          [-5.5506, 33.8947],
          [-5.5539, 33.8938],
          [-5.5551, 33.8964],
        ]),
      },
      {
        name: "Parcelle Sud - Tomate",
        area: 1.94,
        soil: "sableux",
        irrigation: "Goutte-à-goutte",
        culture: cultureTomate,
        itin: itinTomate,
        previous: "Jachère",
        poly: polygon([
          [-5.5611, 33.8932],
          [-5.5576, 33.894],
          [-5.5567, 33.8914],
          [-5.5602, 33.8908],
          [-5.5611, 33.8932],
        ]),
      },
    ];

    const parcelIds = [];
    for (const parcel of parcels) {
      const row = await client.query(
        `INSERT INTO parcelle
         (id_exploitation,nom_parcelle,superficie_parcelle,type_sol,methode_irrigation,coordonnees_polygone)
         VALUES ($1,$2,$3,$4,$5,$6)
         RETURNING id_parcelle`,
        [
          idExploitation,
          parcel.name,
          parcel.area,
          parcel.soil,
          parcel.irrigation,
          parcel.poly,
        ],
      );
      const idParcelle = Number(row.rows[0].id_parcelle);
      parcelIds.push(idParcelle);
      await client.query(
        `INSERT INTO parcelle_culture
         (id_parcelle,id_culture,id_itineraire,date_debut,date_fin,precedent_cultural)
         VALUES ($1,$2,$3,$4,$5,$6)`,
        [
          idParcelle,
          parcel.culture,
          parcel.itin,
          "2026-06-01",
          null,
          parcel.previous,
        ],
      );
    }

    await client.query(
      `INSERT INTO main_oeuvre
       (cin,id_exploitation,nom_mo,type_mo,poste,cout,type_main_oeuvre,nom,prenom,telephone,
        poste_ou_role,date_entree,cout_horaire_direct,actif,remarque,mode_remuneration_defaut,
        tarif_defaut,tache_habituelle)
       VALUES
       ($2,$1,'Karim Benali','permanent','Tractoriste',25,'permanent','Benali','Karim',
        '+212661111111','Tractoriste','2024-01-10',25,true,'Salarié permanent de démonstration',
        null,null,'Conducteur d’engin'),
       ($3,$1,'Ahmed El Amrani','occasionnel_individuel','Manœuvre polyvalent',120,
        'occasionnel_individuel','El Amrani','Ahmed','+212662222222','Manœuvre polyvalent',
        null,null,true,'Ouvrier occasionnel réutilisable','journalier',120,'Manœuvre'),
       ($4,$1,'Équipe récolte Douar A','equipe_saisonniere','Récolte et plantation',110,
        'equipe_saisonniere','Équipe récolte Douar A',null,'+212663333333','Récolte et plantation',
        null,null,true,'Équipe saisonnière de démonstration','personne_jour',110,'Cueilleur'),
       ($5,$1,'Prestataire local','prestataire','Travaux à forfait',450,'prestataire',
        'Prestataire local',null,'+212664444444','Travaux à forfait',null,null,true,
        'Prestataire de démonstration','hectare',450,'Autre')`,
      [
        idExploitation,
        cinPermanent,
        cinOccasionnel,
        cinEquipe,
        cinPrestataire,
      ],
    );

    await client.query(
      `INSERT INTO meteo
       (id_exploitation,latitude,longitude,date_mesure,temperature,humidite,precipitation,pluie,
        vitesse_vent,direction_vent,code_meteo,source,payload)
       VALUES ($1,33.89515,-5.55835,CURRENT_TIMESTAMP,22,54,0,0,12,280,2,'seed',
        jsonb_build_object('description','partiellement nuageux'))`,
      [idExploitation],
    );
    for (let h = 0; h < 24; h += 3) {
      await client.query(
        `INSERT INTO meteo_prevision
         (id_exploitation,latitude,longitude,date_prevision,temperature,humidite,
          probabilite_precipitation,precipitation,pluie,vitesse_vent,rafales_vent,
          code_meteo,source,payload)
         VALUES ($1,33.89515,-5.55835,CURRENT_DATE + ($2 || ' hours')::interval,
          $3,$4,$5,$6,$6,$7,$8,$9,'seed',
          jsonb_build_object('description',$10::text))`,
        [
          idExploitation,
          h,
          18 + h / 3,
          60 - h,
          h >= 15 ? 30 : 5,
          h >= 15 ? 0.4 : 0,
          9 + h / 3,
          18 + h / 2,
          h >= 15 ? 61 : 2,
          h >= 15 ? "pluie faible possible" : "partiellement nuageux",
        ],
      );
    }

    const npk = await createStock({
      idExploitation,
      category: "fertilisant",
      quantity: 120,
      unit: "kg",
      threshold: 20,
      lot: "NPK-2026-01",
      expiration: "2027-05-14",
      name: "NPK 15-15-15",
      typeDetail: "NPK",
      unitPrice: 6.5,
      supplier: "Coopérative Meknès",
      extra: { composition: "15-15-15", marque: "AgroMix" },
    });
    await createStock({
      idExploitation,
      category: "produit_phyto",
      quantity: 12,
      unit: "kg",
      threshold: 3,
      lot: "PHY-2026-01",
      expiration: "2027-01-30",
      name: "Ridomil Gold MZ",
      typeDetail: "Fongicide",
      unitPrice: 145,
      supplier: "Phyto Meknès",
      extra: {
        matiere_active: "Mancozèbe + métalaxyl-M",
        marque: "Syngenta",
      },
    });
    await createStock({
      idExploitation,
      category: "semence",
      quantity: 8,
      unit: "kg",
      threshold: 2,
      lot: "SEM-2026-01",
      expiration: "2026-12-31",
      name: "Semence oignon Jaune de Valence",
      typeDetail: "Semence maraîchère",
      unitPrice: 280,
      supplier: "Semences Maroc",
      extra: { variete: "Jaune de Valence", culture_associee: "Oignon" },
    });

    const op1 = await client.query(
      `INSERT INTO operation_agricole
       (id_parcelle,categorie_operation,type_operation,type_detaille,date_operation,duree_operation,
        duree_heures,multi_jours,nombre_jours,surface_concernee,remarques,details_techniques,
        origine_operation,cout_main_oeuvre,cout_intrants,cout_operation)
       VALUES ($1,'Preparation du sol','Préparation du sol','Labour',CURRENT_DATE,4,4,false,1,2.12,
        'Opération de démonstration avec permanent et ouvrier occasionnel',
        jsonb_build_object('profondeur_cm',25),'realisation',220,65,285)
       RETURNING id_operation`,
      [parcelIds[0]],
    );
    const idOp1 = Number(op1.rows[0].id_operation);
    await client.query(
      `INSERT INTO operation_main_oeuvre
       (id_operation,cin,id_main_oeuvre,type_intervenant_snapshot,nom_snapshot,tache,mode_remuneration,
        tarif_snapshot,duree_heures_imputee,nombre_jours_imputes,nombre_ouvriers,quantite_facturee,
        cout_total,remarque)
       SELECT $1::int, cin, id_main_oeuvre, type_main_oeuvre, nom_mo, 'Conducteur d’engin',
        'horaire', 25::numeric, 4::numeric, null::numeric, null::int, null::numeric, 100::numeric, 'Temps imputé au permanent'
        FROM main_oeuvre WHERE cin=$2
       UNION ALL
       SELECT $1::int, cin, id_main_oeuvre, type_main_oeuvre, nom_mo, 'Manœuvre',
        'journalier', 120::numeric, null::numeric, 1::numeric, null::int, null::numeric, 120::numeric, 'Renfort occasionnel'
        FROM main_oeuvre WHERE cin=$3`,
      [idOp1, cinPermanent, cinOccasionnel],
    );
    await client.query(
      `INSERT INTO operation_intrant (id_operation,type_intrant,id_fertilisant,quantite_utilisee)
       VALUES ($1,'fertilisant',$2,10)`,
      [idOp1, npk.idIntrant],
    );
    await client.query(
      `INSERT INTO mouvement_stock_intrant
       (id_exploitation,id_stock,type_intrant,id_fertilisant,nom_intrant,type_mouvement,date_mouvement,
        quantite,unite,prix_unitaire,source_module,reference_type,reference_id,note,lot,date_expiration)
       VALUES ($1,$2,'fertilisant',$3,'NPK 15-15-15','utilisation_operation',CURRENT_DATE,
        10,'kg',6.5,'operations','operation_intrant',$4,'Consommation simulée par opération',
        'NPK-2026-01','2027-05-14')`,
      [idExploitation, npk.idStock, npk.idIntrant, idOp1],
    );
    await client.query("UPDATE stock SET quantite_stock=110 WHERE id_stock=$1", [
      npk.idStock,
    ]);

    const op2 = await client.query(
      `INSERT INTO operation_agricole
       (id_parcelle,categorie_operation,type_operation,type_detaille,date_operation,duree_operation,
        duree_heures,multi_jours,nombre_jours,surface_concernee,remarques,details_techniques,
        origine_operation,cout_main_oeuvre,cout_operation)
       VALUES ($1,'Recolte','Récolte','Récolte manuelle',CURRENT_DATE,6,6,false,1,1.94,
        'Opération de démonstration avec équipe saisonnière et prestataire',
        jsonb_build_object('quantite_recoltee',2.5,'unite','tonne'),'realisation',1533,1533)
       RETURNING id_operation`,
      [parcelIds[2]],
    );
    const idOp2 = Number(op2.rows[0].id_operation);
    await client.query(
      `INSERT INTO operation_main_oeuvre
       (id_operation,cin,id_main_oeuvre,type_intervenant_snapshot,nom_snapshot,tache,mode_remuneration,
        tarif_snapshot,duree_heures_imputee,nombre_jours_imputes,nombre_ouvriers,quantite_facturee,
        cout_total,remarque)
       SELECT $1::int, cin, id_main_oeuvre, type_main_oeuvre, nom_mo, 'Cueilleur',
        'personne_jour', 110::numeric, null::numeric, 1::numeric, 6::int, null::numeric, 660::numeric, 'Équipe de récolte'
        FROM main_oeuvre WHERE cin=$2
       UNION ALL
       SELECT $1::int, cin, id_main_oeuvre, type_main_oeuvre, nom_mo, 'Autre',
        'hectare', 450::numeric, null::numeric, null::numeric, null::int, 1.94::numeric, 873::numeric, 'Prestation facturée à l’hectare'
        FROM main_oeuvre WHERE cin=$3`,
      [idOp2, cinEquipe, cinPrestataire],
    );

    await cleanupOrphans();
    await client.query("COMMIT");

    console.log(
      JSON.stringify(
        {
          email,
          password,
          id_exploitant: idExploitant,
          id_exploitation: idExploitation,
          parcelles: parcelIds,
          operations: [idOp1, idOp2],
          main_oeuvre: [
            cinPermanent,
            cinOccasionnel,
            cinEquipe,
            cinPrestataire,
          ],
        },
        null,
        2,
      ),
    );
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    await client.end();
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
