const { Client } = require('pg');
const { randomBytes, scryptSync } = require('node:crypto');

function hashPassword(password) {
  const salt = randomBytes(16).toString('hex');
  const hash = scryptSync(password, salt, 64).toString('hex');
  return `scrypt$${salt}$${hash}`;
}

const PASSWORD_HASH = hashPassword('Demo1234!');

async function seed() {
  const client = new Client({
    host: 'localhost',
    port: 5432,
    user: 'postgres',
    password: '01102003',
    database: 'AgriSense',
  });

  await client.connect();

  try {
    await client.query('BEGIN');

    // 1. Exploitant
    const explRes = await client.query(
      `INSERT INTO exploitant (nom, prenom, email, mot_de_passe, telephone, adresse)
       VALUES ('Demo', 'Complet', 'demo.complet@agrisense.test', $1, '0612345678', 'Zone rurale, Maroc')
       RETURNING id_exploitant`,
      [PASSWORD_HASH]
    );
    const idExploitant = explRes.rows[0].id_exploitant;
    console.log('Exploitant:', idExploitant);

    // 2. Exploitation
    const expRes = await client.query(
      `INSERT INTO exploitation (id_exploitant, nom_exploitation, superficie_exp, longitude, latitude, nombre_parcelle)
       VALUES ($1, 'Exploitation Démo Complète', 45.5, -7.5, 33.2, 3)
       RETURNING id_exploitation`,
      [idExploitant]
    );
    const idExploitation = expRes.rows[0].id_exploitation;
    console.log('Exploitation:', idExploitation);

    // 3. Parcelles
    const parcelles = [
      { nom: 'Parcelle Nord - Blé', surface: 12.5, sol: 'Limoneux', irrigation: 'Goutte-à-goutte' },
      { nom: 'Parcelle Est - Maïs', surface: 18.0, sol: 'Argileux', irrigation: 'Gravitationnelle' },
      { nom: 'Parcelle Sud - Tomate', surface: 15.0, sol: 'Sableux-limoneux', irrigation: 'Aspersion' },
    ];
    const parcelleIds = [];
    for (const p of parcelles) {
      const r = await client.query(
        `INSERT INTO parcelle (id_exploitation, nom_parcelle, superficie_parcelle, type_sol, methode_irrigation)
         VALUES ($1, $2, $3, $4, $5) RETURNING id_parcelle`,
        [idExploitation, p.nom, p.surface, p.sol, p.irrigation]
      );
      parcelleIds.push(r.rows[0].id_parcelle);
    }
    console.log('Parcelles:', parcelleIds);

    // 4. Cultures (créer des cultures spécifiques démo pour éviter les doublons)
    const cultureNames = ['Blé dur PFE', 'Maïs grain PFE', 'Tomate PFE'];
    const cultures = [];
    for (const nom of cultureNames) {
      const r = await client.query(
        `INSERT INTO culture (nom_culture, variete) VALUES ($1, $2) RETURNING id_culture`,
        [nom, 'Variété locale']
      );
      cultures.push({ id_culture: r.rows[0].id_culture, nom_culture: nom });
    }
    console.log('Cultures:', cultures.map(c => c.nom_culture));

    // 5. Itinéraires
    let itineraires = (await client.query("SELECT id_itineraire FROM itineraire_cultural LIMIT 3")).rows;
    if (itineraires.length < 3) {
      for (let i = itineraires.length; i < 3; i++) {
        const r = await client.query(
          `INSERT INTO itineraire_cultural (nom_itineraire, description) VALUES ($1, $2) RETURNING id_itineraire`,
          [`Itinéraire ${i + 1}`, 'Itinéraire technique de démonstration']
        );
        itineraires.push({ id_itineraire: r.rows[0].id_itineraire });
      }
    }

    // 6. Parcelle-culture
    const pcIds = [];
    for (let i = 0; i < 3; i++) {
      const r = await client.query(
        `INSERT INTO parcelle_culture (id_parcelle, id_culture, id_itineraire, date_debut, date_fin, precedent_cultural)
         VALUES ($1, $2, $3, $4, $5, $6) RETURNING id_parcelle_culture`,
        [parcelleIds[i], cultures[i].id_culture, itineraires[i].id_itineraire,
         '2024-10-01', '2025-06-30', i === 0 ? 'Jachère' : (i === 1 ? 'Blé dur' : 'Maïs grain')]
      );
      pcIds.push(r.rows[0].id_parcelle_culture);
    }
    console.log('Parcelle-cultures:', pcIds);

    // 7. Plan opératoire + plan_cultural
    const planIds = [];
    const planCulturalIds = [];
    for (let i = 0; i < 3; i++) {
      const r = await client.query(
        `INSERT INTO plan_operatoire (id_parcelle_culture, date_demande, date_operation, etat)
         VALUES ($1, $2, $3, $4) RETURNING id_plan`,
        [pcIds[i], '2024-10-01', '2024-10-15', 'actif']
      );
      planIds.push(r.rows[0].id_plan);

      const cultureName = cultures[i].nom_culture;
      const r2 = await client.query(
        `INSERT INTO plan_cultural (id_parcelle, id_parcelle_culture, culture, variete, date_j0_choisie, campagne, actif, type_plan, origine_plan)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING id_plan`,
        [parcelleIds[i], pcIds[i], cultureName, 'Variété locale', '2024-10-01', '2024-2025', true, 'standard', 'utilisateur']
      );
      planCulturalIds.push(r2.rows[0].id_plan);
    }
    console.log('Plans:', planIds);
    console.log('Plans culturels:', planCulturalIds);

    // 8. Main d'oeuvre
    const moIds = [];
    const employes = [
      { nom: 'Ahmed', prenom: 'Benali', cin: 'AB123456', type: 'permanent', poste: 'Chef de culture', cout: 25, salaire: 3500 },
      { nom: 'Karim', prenom: 'El Amrani', cin: 'KE789012', type: 'occasionnel', poste: 'Ouvrier agricole', cout: 80, salaire: null },
      { nom: 'Fatima', prenom: 'Zahra', cin: 'FZ345678', type: 'permanent', poste: 'Responsable irrigation', cout: 22, salaire: 3200 },
    ];
    for (const e of employes) {
      const r = await client.query(
        `INSERT INTO main_oeuvre (id_exploitation, cin, nom, prenom, type_main_oeuvre, poste_ou_role, cout_horaire_retenu_mad_h, salaire_mensuel_mad, actif, date_entree)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, true, '2023-01-15') RETURNING id_main_oeuvre`,
        [idExploitation, e.cin, e.nom, e.prenom, e.type, e.poste, e.cout, e.salaire]
      );
      moIds.push(r.rows[0].id_main_oeuvre);
    }
    console.log('Main d oeuvre:', moIds);

    // 9. Equipements
    const eqIds = [];
    const equipements = [
      { nom: 'Tracteur New Holland T5', type: 'tracteur', carburant: 'Diesel', conso: 8.5, cout: 120, prix: 450000 },
      { nom: 'Semoir Kuhn', type: 'semoir', carburant: null, conso: 0, cout: 45, prix: 85000 },
      { nom: 'Pulvérisateur Berthoud', type: 'pulverisateur', carburant: null, conso: 0, cout: 35, prix: 62000 },
    ];
    for (const e of equipements) {
      const r = await client.query(
        `INSERT INTO equipement_materiel (id_exploitation, type_em, nom_interne, type_carburant, consommation_moyenne_l_h, cout_horaire_hors_carburant_mad_h, prix_achat_mad, actif, date_acquisition)
         VALUES ($1, $2, $3, $4, $5, $6, $7, true, '2022-03-10') RETURNING id_em`,
        [idExploitation, e.type, e.nom, e.carburant, e.conso, e.cout, e.prix]
      );
      eqIds.push(r.rows[0].id_em);
    }
    console.log('Equipements:', eqIds);

    // 10. Stocks (carburant, semence, fertilisant, phyto)
    const stockRes = await client.query(
      `INSERT INTO stock (id_exploitation, type_stock_intrant, quantite_stock, unite, lot)
       VALUES ($1, 'Carburant Diesel', 500, 'L', 'LOT-DIESEL-001') RETURNING id_stock`,
      [idExploitation]
    );
    const idStockCarb = stockRes.rows[0].id_stock;

    const stockSem = await client.query(
      `INSERT INTO stock (id_exploitation, type_stock_intrant, quantite_stock, unite, lot)
       VALUES ($1, 'Semence Blé dur Mehdia', 200, 'kg', 'LOT-SEM-001') RETURNING id_stock`,
      [idExploitation]
    );
    const idStockSem = stockSem.rows[0].id_stock;

    const stockFert = await client.query(
      `INSERT INTO stock (id_exploitation, type_stock_intrant, quantite_stock, unite, lot)
       VALUES ($1, 'Fertilisant NPK 15-15-15', 500, 'kg', 'LOT-FERT-001') RETURNING id_stock`,
      [idExploitation]
    );
    const idStockFert = stockFert.rows[0].id_stock;

    const stockPhyto = await client.query(
      `INSERT INTO stock (id_exploitation, type_stock_intrant, quantite_stock, unite, lot)
       VALUES ($1, 'Herbicide Glyphosate 480', 50, 'L', 'LOT-PHYTO-001') RETURNING id_stock`,
      [idExploitation]
    );
    const idStockPhyto = stockPhyto.rows[0].id_stock;

    // Carburant stock
    const carbRes = await client.query(
      `INSERT INTO carburant_stock (id_stock, type_carburant, prix_unitaire, unite, marque)
       VALUES ($1, 'Diesel', 13.5, 'L', 'TotalEnergies') RETURNING id_carburant`,
      [idStockCarb]
    );
    const idCarburant = carbRes.rows[0].id_carburant;

    // Semence
    const semRes = await client.query(
      `INSERT INTO semence (id_stock, nom_semence, type_semence, prix_unitaire, variete, culture_associee, unite)
       VALUES ($1, 'Semence Blé dur Mehdia', 'Certifiée', 18.5, 'Mehdia', 'Blé dur', 'kg') RETURNING id_semence`,
      [idStockSem]
    );
    const idSemence = semRes.rows[0].id_semence;

    // Fertilisant
    const fertRes = await client.query(
      `INSERT INTO fertilisant (id_stock, nom_fertilisant, type_fertilisant, prix_unitaire, composition, marque, unite)
       VALUES ($1, 'NPK 15-15-15', 'Engrais complexe', 12.0, '15-15-15', 'OCP', 'kg') RETURNING id_fertilisant`,
      [idStockFert]
    );
    const idFertilisant = fertRes.rows[0].id_fertilisant;

    // Produit phyto
    const phytoRes = await client.query(
      `INSERT INTO produit_phytosanitaire (id_stock, nom_produit, type_produit, dose_conseillee, prix_unitaire, matiere_active, marque, unite, forme_produit)
       VALUES ($1, 'Glyphosate 480', 'Herbicide', 3.0, 45.0, 'Glyphosate', 'Monsanto', 'L', 'Liquide') RETURNING id_produit_phyto`,
      [idStockPhyto]
    );
    const idProduitPhyto = phytoRes.rows[0].id_produit_phyto;

    console.log('Stocks créés');

    // 11. Operations
    const operations = [
      // Parcelle 1 - Blé
      { plan: planIds[0], parcelle: parcelleIds[0], type: 'Labour', cat: 'Travail du sol', date: '2024-10-20', duree: 4, mo: [0, 2], eq: [0], intrant: null, fuel: 34 },
      { plan: planIds[0], parcelle: parcelleIds[0], type: 'Semis', cat: 'Semis', date: '2024-11-05', duree: 3, mo: [0], eq: [1], intrant: 'semence', fuel: 0 },
      { plan: planIds[0], parcelle: parcelleIds[0], type: 'Fertilisation', cat: 'Fertilisation', date: '2024-12-10', duree: 2, mo: [1], eq: [0], intrant: 'fertilisant', fuel: 17 },
      { plan: planIds[0], parcelle: parcelleIds[0], type: 'Traitement phytosanitaire', cat: 'Protection des cultures', date: '2025-02-15', duree: 2, mo: [1], eq: [2], intrant: 'phyto', fuel: 0 },
      { plan: planIds[0], parcelle: parcelleIds[0], type: 'Récolte', cat: 'Récolte', date: '2025-06-20', duree: 6, mo: [0, 1], eq: [0], intrant: null, fuel: 51 },
      // Parcelle 2 - Maïs
      { plan: planIds[1], parcelle: parcelleIds[1], type: 'Labour', cat: 'Travail du sol', date: '2024-11-01', duree: 5, mo: [0, 2], eq: [0], intrant: null, fuel: 42.5 },
      { plan: planIds[1], parcelle: parcelleIds[1], type: 'Semis', cat: 'Semis', date: '2025-03-15', duree: 3, mo: [0], eq: [1], intrant: 'semence', fuel: 0 },
      { plan: planIds[1], parcelle: parcelleIds[1], type: 'Fertilisation', cat: 'Fertilisation', date: '2025-04-20', duree: 2, mo: [1], eq: [0], intrant: 'fertilisant', fuel: 25.5 },
      { plan: planIds[1], parcelle: parcelleIds[1], type: 'Irrigation', cat: 'Irrigation', date: '2025-05-10', duree: 1, mo: [2], eq: null, intrant: null, fuel: 0 },
      { plan: planIds[1], parcelle: parcelleIds[1], type: 'Récolte', cat: 'Récolte', date: '2025-08-25', duree: 7, mo: [0, 1], eq: [0], intrant: null, fuel: 59.5 },
      // Parcelle 3 - Tomate
      { plan: planIds[2], parcelle: parcelleIds[2], type: 'Préparation du sol', cat: 'Travail du sol', date: '2024-12-01', duree: 4, mo: [0, 2], eq: [0], intrant: null, fuel: 34 },
      { plan: planIds[2], parcelle: parcelleIds[2], type: 'Plantation', cat: 'Plantation', date: '2025-01-20', duree: 5, mo: [0, 1], eq: null, intrant: 'semence', fuel: 0 },
      { plan: planIds[2], parcelle: parcelleIds[2], type: 'Fertilisation', cat: 'Fertilisation', date: '2025-02-28', duree: 2, mo: [1], eq: [0], intrant: 'fertilisant', fuel: 17 },
      { plan: planIds[2], parcelle: parcelleIds[2], type: 'Traitement phytosanitaire', cat: 'Protection des cultures', date: '2025-03-25', duree: 2, mo: [1], eq: [2], intrant: 'phyto', fuel: 0 },
      { plan: planIds[2], parcelle: parcelleIds[2], type: 'Récolte', cat: 'Récolte', date: '2025-05-15', duree: 8, mo: [0, 1], eq: [0], intrant: null, fuel: 68 },
    ];

    const opIds = [];
    for (const o of operations) {
      const r = await client.query(
        `INSERT INTO operation_agricole (id_plan, id_parcelle, type_operation, date_operation, duree_heures, origine_operation, categorie_operation, surface_concernee)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id_operation`,
        [o.plan, o.parcelle, o.type, o.date, o.duree, 'realisation', o.cat, parcelles.find(p => parcelleIds[parcelles.indexOf(p)] === o.parcelle)?.surface || 15]
      );
      opIds.push(r.rows[0].id_operation);
    }
    console.log('Operations:', opIds.length);

    // Lignes de coût
    for (let i = 0; i < operations.length; i++) {
      const o = operations[i];
      const idOp = opIds[i];

      // Main d'oeuvre
      if (o.mo) {
        for (const mi of o.mo) {
          const mo = employes[mi];
          await client.query(
            `INSERT INTO operation_main_oeuvre (id_operation, id_main_oeuvre, cout_total, tarif_snapshot)
             VALUES ($1, $2, $3, $4)`,
            [idOp, moIds[mi], mo.cout * o.duree, mo.cout]
          );
        }
      }

      // Equipement
      if (o.eq) {
        for (const ei of o.eq) {
          const eq = equipements[ei];
          const fuelCost = o.fuel ? o.fuel * 13.5 : 0;
          const equipCost = eq.cout * o.duree;
          await client.query(
            `INSERT INTO operation_equipement (id_operation, id_equipement_permanent, type_usage, cout_total_equipement_mad, cout_carburant_mad, duree_utilisation_heures)
             VALUES ($1, $2, $3, $4, $5, $6)`,
            [idOp, eqIds[ei], 'permanent', equipCost + fuelCost, fuelCost, o.duree]
          );
        }
      }

      // Intrants
      if (o.intrant === 'semence') {
        const qte = o.parcelle === parcelleIds[0] ? 150 : (o.parcelle === parcelleIds[1] ? 200 : 100);
        await client.query(
          `INSERT INTO operation_intrant (id_operation, type_intrant, id_semence, quantite_utilisee, cout_total)
           VALUES ($1, $2, $3, $4, $5)`,
          [idOp, 'semence', idSemence, qte, qte * 18.5]
        );
      } else if (o.intrant === 'fertilisant') {
        const qte = o.parcelle === parcelleIds[0] ? 250 : (o.parcelle === parcelleIds[1] ? 300 : 200);
        await client.query(
          `INSERT INTO operation_intrant (id_operation, type_intrant, id_fertilisant, quantite_utilisee, cout_total)
           VALUES ($1, $2, $3, $4, $5)`,
          [idOp, 'fertilisant', idFertilisant, qte, qte * 12.0]
        );
      } else if (o.intrant === 'phyto') {
        const qte = o.parcelle === parcelleIds[0] ? 15 : 20;
        await client.query(
          `INSERT INTO operation_intrant (id_operation, type_intrant, id_produit_phyto, quantite_utilisee, cout_total)
           VALUES ($1, $2, $3, $4, $5)`,
          [idOp, 'produit_phyto', idProduitPhyto, qte, qte * 45.0]
        );
      }
    }
    console.log('Lignes de cout inserees');

    // Recalcul des coûts
    for (const idOp of opIds) {
      await client.query(
        `UPDATE operation_agricole SET
          cout_main_oeuvre = (SELECT COALESCE(SUM(cout_total), 0) FROM operation_main_oeuvre WHERE id_operation = $1),
          cout_equipement = (SELECT COALESCE(SUM(cout_total_equipement_mad - COALESCE(cout_carburant_mad, 0)), 0) FROM operation_equipement WHERE id_operation = $1),
          cout_carburant_mad = (SELECT COALESCE(SUM(cout_carburant_mad), 0) FROM operation_equipement WHERE id_operation = $1),
          cout_intrants = (SELECT COALESCE(SUM(cout_total), 0) FROM operation_intrant WHERE id_operation = $1),
          cout_total_operation = (
            (SELECT COALESCE(SUM(cout_total), 0) FROM operation_main_oeuvre WHERE id_operation = $1) +
            (SELECT COALESCE(SUM(cout_total_equipement_mad - COALESCE(cout_carburant_mad, 0)), 0) FROM operation_equipement WHERE id_operation = $1) +
            (SELECT COALESCE(SUM(cout_carburant_mad), 0) FROM operation_equipement WHERE id_operation = $1) +
            (SELECT COALESCE(SUM(cout_total), 0) FROM operation_intrant WHERE id_operation = $1)
          )
         WHERE id_operation = $1`,
        [idOp]
      );
    }
    console.log('Couts recalcules');

    // 12. Recoltes + lots + ventes
    const recoltes = [
      { pc: pcIds[0], parcelle: parcelleIds[0], date: '2025-06-25', qte: 42, qualite: 'A', prix: 3.2 },
      { pc: pcIds[1], parcelle: parcelleIds[1], date: '2025-08-30', qte: 65, qualite: 'B', prix: 2.8 },
      { pc: pcIds[2], parcelle: parcelleIds[2], date: '2025-05-20', qte: 28, qualite: 'A', prix: 4.5 },
    ];

    for (const rec of recoltes) {
      const cultureSnapshot = rec.pc === pcIds[0] ? 'Blé dur PFE' : (rec.pc === pcIds[1] ? 'Maïs grain PFE' : 'Tomate PFE');
      const rRec = await client.query(
        `INSERT INTO recolte (id_exploitation, id_parcelle_culture, id_parcelle, date_recolte, quantite_recoltee, unite_recolte, mode_recolte, qualite, culture_snapshot, variete_snapshot)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING id_recolte`,
        [idExploitation, rec.pc, rec.parcelle, rec.date, rec.qte, 'kg', 'manuelle', rec.qualite, cultureSnapshot, 'Variété locale']
      );
      const idRecolte = rRec.rows[0].id_recolte;

      const rLot = await client.query(
        `INSERT INTO lot_recolte (id_recolte, id_parcelle, id_exploitation, numero_lot, culture_snapshot, variete_snapshot, quantite_initiale, quantite_restante, unite, qualite, statut, date_recolte)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12) RETURNING id_lot_recolte`,
        [idRecolte, rec.parcelle, idExploitation, `LOT-${rec.date.replace(/-/g, '')}-001`, rec.pc === pcIds[0] ? 'Blé dur PFE' : (rec.pc === pcIds[1] ? 'Maïs grain PFE' : 'Tomate PFE'), 'Variété locale', rec.qte, rec.qte * 0.6, 'kg', rec.qualite, 'disponible', rec.date]
      );
      const idLot = rLot.rows[0].id_lot_recolte;

      await client.query(
        `INSERT INTO vente (id_lot_recolte, id_recolte, id_parcelle, id_parcelle_culture, date_vente, quantite_vendue, prix_unitaire, acheteur, unite_quantite)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
        [idLot, idRecolte, rec.parcelle, rec.pc, rec.date, rec.qte * 0.4, rec.prix, 'Coopérative Agricole du Gharb', 'kg']
      );
    }
    console.log('Recoltes, lots et ventes crees');

    // 13. Planifications (operation_planifiee + stade_planifie)
    const planifOps = [
      { plan: planCulturalIds[0], culture: 'Blé dur PFE', type: 'Labour', cat: 'Travail du sol', date: '2025-10-20' },
      { plan: planCulturalIds[0], culture: 'Blé dur PFE', type: 'Semis', cat: 'Semis', date: '2025-11-10' },
      { plan: planCulturalIds[1], culture: 'Maïs grain PFE', type: 'Labour', cat: 'Travail du sol', date: '2025-10-15' },
      { plan: planCulturalIds[2], culture: 'Tomate PFE', type: 'Préparation du sol', cat: 'Travail du sol', date: '2025-11-01' },
    ];

    for (const p of planifOps) {
      await client.query(
        `INSERT INTO operation_planifiee (id_plan, culture, variete, nom_operation, categorie_operation, date_planifiee_utilisateur, statut_execution, visible_accueil, operation_code, date_debut_calculee, date_cible_calculee, date_fin_calculee)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)`,
        [p.plan, p.culture, 'Variété locale', p.type, p.cat, p.date, 'planifie', true, p.type.toUpperCase().replace(/ /g, '_'), p.date, p.date, p.date]
      );
    }
    console.log('Planifications creees');

    await client.query('COMMIT');
    console.log('\n=== COMPTE DEMO CREE ===');
    console.log('Email   : demo.complet@agrisense.test');
    console.log('Password: Demo1234!');
    console.log('Exploitant ID:', idExploitant);
    console.log('Exploitation ID:', idExploitation);

  } catch (err) {
    await client.query('ROLLBACK');
    console.error('ERREUR:', err);
  } finally {
    await client.end();
  }
}

seed();
