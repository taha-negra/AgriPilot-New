BEGIN;

TRUNCATE TABLE
  chatbot,
  meteo,
  analyse_economique,
  vente,
  client,
  production,
  operation_intrant,
  produit_phytosanitaire,
  fertilisant,
  semence,
  stock,
  operation_equipement,
  equipement_materiel,
  fournisseur,
  operation_main_oeuvre,
  main_oeuvre,
  operation_agricole,
  plan_operatoire,
  parcelle_culture,
  itineraire_cultural,
  culture,
  parcelle,
  exploitation,
  exploitant
RESTART IDENTITY CASCADE;

INSERT INTO exploitant (nom, prenom, email, mot_de_passe, telephone, adresse)
SELECT
  (ARRAY['El Amrani', 'Benali', 'Ait Ali', 'Mansouri', 'Haddad', 'Berrada', 'Ouazzani', 'Fassi', 'Naciri', 'Lahlou'])[((g - 1) % 10) + 1] || ' ' || g,
  (ARRAY['Taha', 'Youssef', 'Sara', 'Imane', 'Omar', 'Hajar', 'Mehdi', 'Nadia', 'Karim', 'Salma'])[((g - 1) % 10) + 1],
  'exploitant' || g || '@agrisense.test',
  'demo123',
  '+2126' || LPAD(g::text, 8, '0'),
  'Adresse agricole numero ' || g || ', Maroc'
FROM generate_series(1, 50) AS g;

INSERT INTO exploitation (id_exploitant, nom_exploitation, superficie_exp, longitude, latitude, nombre_parcelle)
SELECT
  id_exploitant,
  'Exploitation AgriSense ' || id_exploitant,
  ROUND((10 + ((id_exploitant % 25) * 1.35))::numeric, 2),
  ROUND((-9.800000 + (id_exploitant * 0.015))::numeric, 6),
  ROUND((30.100000 + (id_exploitant * 0.010))::numeric, 6),
  2
FROM exploitant
ORDER BY id_exploitant;

INSERT INTO parcelle (id_exploitation, nom_parcelle, superficie_parcelle, type_sol, methode_irrigation, coordonnees_polygone)
SELECT
  e.id_exploitation,
  'Parcelle ' || zone_no || ' - Exploitation ' || e.id_exploitation,
  ROUND((3.20 + (((e.id_exploitation + zone_no) % 9) * 0.75))::numeric, 2),
  (ARRAY['argileux', 'limoneux', 'sableux', 'limono-argileux', 'calcaire'])[((e.id_exploitation + zone_no - 1) % 5) + 1],
  (ARRAY['goutte-a-goutte', 'aspersion', 'gravitaire', 'pivot'])[((e.id_exploitation + zone_no - 1) % 4) + 1],
  jsonb_build_object(
    'type',
    'Polygon',
    'coordinates',
    jsonb_build_array(
      jsonb_build_array(
        jsonb_build_array(ROUND((e.longitude + (zone_no * 0.0010))::numeric, 6), ROUND((e.latitude + (zone_no * 0.0010))::numeric, 6)),
        jsonb_build_array(ROUND((e.longitude + (zone_no * 0.0010) + 0.0010)::numeric, 6), ROUND((e.latitude + (zone_no * 0.0010))::numeric, 6)),
        jsonb_build_array(ROUND((e.longitude + (zone_no * 0.0010) + 0.0010)::numeric, 6), ROUND((e.latitude + (zone_no * 0.0010) + 0.0010)::numeric, 6)),
        jsonb_build_array(ROUND((e.longitude + (zone_no * 0.0010))::numeric, 6), ROUND((e.latitude + (zone_no * 0.0010) + 0.0010)::numeric, 6)),
        jsonb_build_array(ROUND((e.longitude + (zone_no * 0.0010))::numeric, 6), ROUND((e.latitude + (zone_no * 0.0010))::numeric, 6))
      )
    )
  )
FROM exploitation e
CROSS JOIN generate_series(1, 2) AS gs(zone_no)
ORDER BY e.id_exploitation, zone_no;

INSERT INTO culture (nom_culture, variete)
VALUES
  ('Tomate', 'Roma VF'),
  ('Pomme de terre', 'Desiree'),
  ('Ble tendre', 'Achtar'),
  ('Mais', 'Hybride F1'),
  ('Olivier', 'Picholine marocaine'),
  ('Agrumes', 'Navel'),
  ('Pasteque', 'Crimson Sweet'),
  ('Oignon', 'Jaune de Valence'),
  ('Poivron', 'California Wonder'),
  ('Luzerne', 'Siriver');

INSERT INTO itineraire_cultural (nom_itineraire, duree_totale)
VALUES
  ('Itineraire maraicher intensif', 120),
  ('Itineraire cereales pluvial', 180),
  ('Itineraire arboriculture', 365),
  ('Itineraire goutte-a-goutte fertilise', 150),
  ('Itineraire biologique', 160),
  ('Itineraire plein champ standard', 130),
  ('Itineraire production fourragere', 90),
  ('Itineraire serre froide', 110);

INSERT INTO parcelle_culture (id_parcelle, id_culture, id_itineraire, date_debut, date_fin)
SELECT
  p.id_parcelle,
  ((p.id_parcelle - 1) % 10) + 1,
  ((p.id_parcelle - 1) % 8) + 1,
  (DATE '2026-01-01' + ((p.id_parcelle % 90) * INTERVAL '1 day'))::date,
  (DATE '2026-01-01' + ((p.id_parcelle % 90) * INTERVAL '1 day') + INTERVAL '120 days')::date
FROM parcelle p
ORDER BY p.id_parcelle;

INSERT INTO plan_operatoire (id_parcelle_culture, date_demande, date_operation, etat)
SELECT
  pc.id_parcelle_culture,
  (pc.date_debut + INTERVAL '2 days')::date,
  (pc.date_debut + INTERVAL '7 days' + ((pc.id_parcelle_culture % 8) * INTERVAL '1 day'))::date,
  (ARRAY['planifie', 'en cours', 'valide', 'termine'])[((pc.id_parcelle_culture - 1) % 4) + 1]
FROM parcelle_culture pc
ORDER BY pc.id_parcelle_culture;

INSERT INTO operation_agricole (id_plan, id_parcelle, type_operation, date_operation, duree_operation, cout_operation)
SELECT
  po.id_plan,
  pc.id_parcelle,
  CASE step_no
    WHEN 1 THEN 'Preparation du sol'
    WHEN 2 THEN 'Fertilisation'
    ELSE 'Traitement phytosanitaire'
  END,
  (po.date_operation + ((step_no - 1) * INTERVAL '12 days'))::date,
  2 + ((po.id_plan + step_no) % 5),
  0
FROM plan_operatoire po
JOIN parcelle_culture pc ON pc.id_parcelle_culture = po.id_parcelle_culture
CROSS JOIN generate_series(1, 3) AS gs(step_no)
ORDER BY po.id_plan, step_no;

INSERT INTO main_oeuvre (id_exploitation, cin, nom_mo, type_mo, poste, cout)
SELECT
  e.id_exploitation,
  'CIN' || LPAD(e.id_exploitation::text, 3, '0') || LPAD(worker_no::text, 3, '0'),
  (ARRAY['Youssef', 'Karim', 'Mehdi', 'Omar', 'Hamza', 'Nadia', 'Salma', 'Imane', 'Hajar', 'Sara'])[((e.id_exploitation + worker_no - 1) % 10) + 1] || ' Ouvrier ' || e.id_exploitation || '-' || worker_no,
  (ARRAY['journalier', 'saisonnier', 'permanent'])[((e.id_exploitation + worker_no - 1) % 3) + 1],
  (ARRAY['ouvrier agricole', 'chef equipe', 'tractoriste', 'technicien irrigation'])[((e.id_exploitation + worker_no - 1) % 4) + 1],
  ROUND((25 + (((e.id_exploitation + worker_no) % 12) * 4.50))::numeric, 2)
FROM exploitation e
CROSS JOIN generate_series(1, 3) AS gs(worker_no)
ORDER BY e.id_exploitation, worker_no;

INSERT INTO operation_main_oeuvre (id_operation, cin)
SELECT
  oa.id_operation,
  mo.cin
FROM operation_agricole oa
JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
CROSS JOIN LATERAL (
  SELECT cin
  FROM main_oeuvre mo
  WHERE mo.id_exploitation = p.id_exploitation
  ORDER BY mo.cin
  LIMIT 2
) mo
ORDER BY oa.id_operation, mo.cin;

INSERT INTO fournisseur (id_exploitant, nom_fournisseur, type_fournisseur, contact, adresse)
SELECT
  ex.id_exploitant,
  'Fournisseur agricole ' || ex.id_exploitant || '-' || supplier_no,
  (ARRAY['intrants', 'materiel', 'semences', 'phytosanitaire'])[((ex.id_exploitant + supplier_no - 1) % 4) + 1],
  '+2125' || LPAD((ex.id_exploitant * 10 + supplier_no)::text, 8, '0'),
  'Zone industrielle agricole exploitant ' || ex.id_exploitant || ', Maroc'
FROM exploitant ex
CROSS JOIN generate_series(1, 2) AS gs(supplier_no)
ORDER BY ex.id_exploitant, supplier_no;

INSERT INTO equipement_materiel (id_exploitation, id_fournisseur, type_em, date_acquisition, cout_utilisation, etat)
SELECT
  e.id_exploitation,
  f.id_fournisseur,
  (ARRAY['tracteur', 'pulverisateur', 'semoir', 'remorque', 'pompe irrigation', 'motoculteur'])[((e.id_exploitation + equipment_no - 1) % 6) + 1],
  (DATE '2023-01-01' + ((e.id_exploitation * 3 + equipment_no) * INTERVAL '11 days'))::date,
  ROUND((40 + (((e.id_exploitation + equipment_no) % 12) * 12.50))::numeric, 2),
  (ARRAY['operationnel', 'maintenance', 'reserve'])[((e.id_exploitation + equipment_no - 1) % 3) + 1]
FROM exploitation e
CROSS JOIN generate_series(1, 2) AS gs(equipment_no)
JOIN LATERAL (
  SELECT id_fournisseur
  FROM fournisseur f
  WHERE f.id_exploitant = e.id_exploitant
  ORDER BY f.id_fournisseur
  OFFSET ((equipment_no - 1) % 2)
  LIMIT 1
) f ON true
ORDER BY e.id_exploitation, equipment_no;

INSERT INTO operation_equipement (id_operation, id_em)
SELECT
  oa.id_operation,
  em.id_em
FROM operation_agricole oa
JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
JOIN LATERAL (
  SELECT id_em
  FROM equipement_materiel em
  WHERE em.id_exploitation = p.id_exploitation
  ORDER BY em.id_em
  LIMIT 1
) em ON true
ORDER BY oa.id_operation;

INSERT INTO stock (id_exploitation, type_stock_intrant, quantite_stock, mouvement_stock, seuil_alerte)
SELECT
  e.id_exploitation,
  st.type_stock_intrant,
  st.base_quantite + (e.id_exploitation * 3),
  'entree initiale',
  st.seuil_alerte
FROM exploitation e
CROSS JOIN (
  VALUES
    (1, 'semences', 500::numeric, 80::numeric),
    (2, 'fertilisants', 1000::numeric, 150::numeric),
    (3, 'produits phytosanitaires', 250::numeric, 40::numeric)
) AS st(sort_order, type_stock_intrant, base_quantite, seuil_alerte)
ORDER BY e.id_exploitation, st.sort_order;

WITH seed_stocks AS (
  SELECT s.*, ROW_NUMBER() OVER (ORDER BY s.id_stock) AS rn
  FROM stock s
  WHERE s.type_stock_intrant = 'semences'
)
INSERT INTO semence (id_stock, nom_semence, type_semence, prix_unitaire)
SELECT
  id_stock,
  (ARRAY['Semence tomate', 'Semence mais', 'Semence oignon', 'Semence poivron', 'Semence luzerne', 'Semence ble'])[((rn - 1) % 6 + 1)::int],
  (ARRAY['maraichere', 'cerealiere', 'fourragere'])[((rn - 1) % 3 + 1)::int],
  ROUND((8 + ((rn % 10) * 1.25))::numeric, 2)
FROM seed_stocks
ORDER BY id_stock;

WITH fertilisant_stocks AS (
  SELECT s.*, ROW_NUMBER() OVER (ORDER BY s.id_stock) AS rn
  FROM stock s
  WHERE s.type_stock_intrant = 'fertilisants'
)
INSERT INTO fertilisant (id_stock, nom_fertilisant, type_fertilisant, prix_unitaire)
SELECT
  id_stock,
  (ARRAY['NPK 15-15-15', 'Uree 46', 'Sulfate potassium', 'Compost organique', 'DAP 18-46'])[((rn - 1) % 5 + 1)::int],
  (ARRAY['granule', 'liquide', 'organique'])[((rn - 1) % 3 + 1)::int],
  ROUND((4.50 + ((rn % 9) * 0.85))::numeric, 2)
FROM fertilisant_stocks
ORDER BY id_stock;

WITH phyto_stocks AS (
  SELECT s.*, ROW_NUMBER() OVER (ORDER BY s.id_stock) AS rn
  FROM stock s
  WHERE s.type_stock_intrant = 'produits phytosanitaires'
)
INSERT INTO produit_phytosanitaire (id_stock, nom_produit, type_produit, dose_conseillee, prix_unitaire)
SELECT
  id_stock,
  (ARRAY['BioFongicide Cuivre', 'Insecticide Neem', 'Herbicide Selectif', 'Soufre mouillable', 'Anti-oidium'])[((rn - 1) % 5 + 1)::int],
  (ARRAY['fongicide', 'insecticide', 'herbicide'])[((rn - 1) % 3 + 1)::int],
  ROUND((1.50 + ((rn % 5) * 0.35))::numeric, 2),
  ROUND((25 + ((rn % 8) * 4.75))::numeric, 2)
FROM phyto_stocks
ORDER BY id_stock;

WITH operation_intrant_seed AS (
  SELECT
    oa.id_operation,
    p.id_exploitation,
    CASE
      WHEN oa.id_operation % 3 = 0 THEN 'semence'
      WHEN oa.id_operation % 3 = 1 THEN 'fertilisant'
      ELSE 'produit_phyto'
    END AS type_intrant,
    ROUND((2 + ((oa.id_operation % 9) * 0.75))::numeric, 2) AS quantite_utilisee
  FROM operation_agricole oa
  JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
)
INSERT INTO operation_intrant (id_operation, type_intrant, id_semence, id_fertilisant, id_produit_phyto, quantite_utilisee)
SELECT
  seed.id_operation,
  seed.type_intrant,
  CASE WHEN seed.type_intrant = 'semence' THEN se.id_semence ELSE NULL END,
  CASE WHEN seed.type_intrant = 'fertilisant' THEN fe.id_fertilisant ELSE NULL END,
  CASE WHEN seed.type_intrant = 'produit_phyto' THEN pp.id_produit_phyto ELSE NULL END,
  seed.quantite_utilisee
FROM operation_intrant_seed seed
LEFT JOIN LATERAL (
  SELECT se.id_semence
  FROM semence se
  JOIN stock s ON s.id_stock = se.id_stock
  WHERE s.id_exploitation = seed.id_exploitation
  ORDER BY se.id_semence
  LIMIT 1
) se ON seed.type_intrant = 'semence'
LEFT JOIN LATERAL (
  SELECT fe.id_fertilisant
  FROM fertilisant fe
  JOIN stock s ON s.id_stock = fe.id_stock
  WHERE s.id_exploitation = seed.id_exploitation
  ORDER BY fe.id_fertilisant
  LIMIT 1
) fe ON seed.type_intrant = 'fertilisant'
LEFT JOIN LATERAL (
  SELECT pp.id_produit_phyto
  FROM produit_phytosanitaire pp
  JOIN stock s ON s.id_stock = pp.id_stock
  WHERE s.id_exploitation = seed.id_exploitation
  ORDER BY pp.id_produit_phyto
  LIMIT 1
) pp ON seed.type_intrant = 'produit_phyto'
ORDER BY seed.id_operation;

WITH used_semence AS (
  SELECT id_semence, SUM(quantite_utilisee) AS qte
  FROM operation_intrant
  WHERE id_semence IS NOT NULL
  GROUP BY id_semence
)
UPDATE stock s
SET quantite_stock = GREATEST(0, COALESCE(s.quantite_stock, 0) - used_semence.qte)
FROM semence se
JOIN used_semence ON used_semence.id_semence = se.id_semence
WHERE s.id_stock = se.id_stock;

WITH used_fertilisant AS (
  SELECT id_fertilisant, SUM(quantite_utilisee) AS qte
  FROM operation_intrant
  WHERE id_fertilisant IS NOT NULL
  GROUP BY id_fertilisant
)
UPDATE stock s
SET quantite_stock = GREATEST(0, COALESCE(s.quantite_stock, 0) - used_fertilisant.qte)
FROM fertilisant fe
JOIN used_fertilisant ON used_fertilisant.id_fertilisant = fe.id_fertilisant
WHERE s.id_stock = fe.id_stock;

WITH used_phyto AS (
  SELECT id_produit_phyto, SUM(quantite_utilisee) AS qte
  FROM operation_intrant
  WHERE id_produit_phyto IS NOT NULL
  GROUP BY id_produit_phyto
)
UPDATE stock s
SET quantite_stock = GREATEST(0, COALESCE(s.quantite_stock, 0) - used_phyto.qte)
FROM produit_phytosanitaire pp
JOIN used_phyto ON used_phyto.id_produit_phyto = pp.id_produit_phyto
WHERE s.id_stock = pp.id_stock;

WITH main_cost AS (
  SELECT omo.id_operation, SUM(COALESCE(oa.duree_operation, 0) * mo.cout) AS cout_main_oeuvre
  FROM operation_main_oeuvre omo
  JOIN operation_agricole oa ON oa.id_operation = omo.id_operation
  JOIN main_oeuvre mo ON mo.cin = omo.cin
  GROUP BY omo.id_operation
),
equipment_cost AS (
  SELECT oe.id_operation, SUM(COALESCE(oa.duree_operation, 0) * em.cout_utilisation) AS cout_equipement
  FROM operation_equipement oe
  JOIN operation_agricole oa ON oa.id_operation = oe.id_operation
  JOIN equipement_materiel em ON em.id_em = oe.id_em
  GROUP BY oe.id_operation
),
intrant_cost AS (
  SELECT
    oi.id_operation,
    SUM(
      CASE
        WHEN oi.id_semence IS NOT NULL THEN oi.quantite_utilisee * se.prix_unitaire
        WHEN oi.id_fertilisant IS NOT NULL THEN oi.quantite_utilisee * fe.prix_unitaire
        WHEN oi.id_produit_phyto IS NOT NULL THEN oi.quantite_utilisee * pp.prix_unitaire
        ELSE 0
      END
    ) AS cout_intrants
  FROM operation_intrant oi
  LEFT JOIN semence se ON se.id_semence = oi.id_semence
  LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
  LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
  GROUP BY oi.id_operation
),
total_cost AS (
  SELECT
    oa.id_operation,
    COALESCE(main_cost.cout_main_oeuvre, 0) + COALESCE(equipment_cost.cout_equipement, 0) + COALESCE(intrant_cost.cout_intrants, 0) AS total
  FROM operation_agricole oa
  LEFT JOIN main_cost ON main_cost.id_operation = oa.id_operation
  LEFT JOIN equipment_cost ON equipment_cost.id_operation = oa.id_operation
  LEFT JOIN intrant_cost ON intrant_cost.id_operation = oa.id_operation
)
UPDATE operation_agricole oa
SET cout_operation = ROUND(total_cost.total::numeric, 2)
FROM total_cost
WHERE oa.id_operation = total_cost.id_operation;

WITH prod_data AS (
  SELECT
    pc.id_parcelle_culture,
    p.superficie_parcelle,
    ROUND((p.superficie_parcelle * (2200 + ((pc.id_parcelle_culture % 7) * 180)))::numeric, 2) AS quantite,
    COALESCE(SUM(oa.cout_operation), 0) AS cout
  FROM parcelle_culture pc
  JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
  LEFT JOIN plan_operatoire po ON po.id_parcelle_culture = pc.id_parcelle_culture
  LEFT JOIN operation_agricole oa ON oa.id_plan = po.id_plan
  GROUP BY pc.id_parcelle_culture, p.superficie_parcelle
)
INSERT INTO production (id_parcelle_culture, quantite_produite, cout_production, rendement_hectare)
SELECT
  id_parcelle_culture,
  quantite,
  ROUND(cout::numeric, 2),
  ROUND((quantite / NULLIF(superficie_parcelle, 0))::numeric, 2)
FROM prod_data
ORDER BY id_parcelle_culture;

INSERT INTO client (id_exploitant, nom_client, type_client, contact)
SELECT
  ex.id_exploitant,
  'Client AgriSense ' || ex.id_exploitant || '-' || client_no,
  (ARRAY['cooperative', 'grossiste', 'marche local', 'industrie agroalimentaire'])[((ex.id_exploitant + client_no - 1) % 4) + 1],
  '+2127' || LPAD((ex.id_exploitant * 10 + client_no)::text, 8, '0')
FROM exploitant ex
CROSS JOIN generate_series(1, 2) AS gs(client_no)
ORDER BY ex.id_exploitant, client_no;

INSERT INTO vente (id_produit, id_client, date_vente, quantite_vendue, prix_unitaire)
SELECT
  pr.id_produit,
  c.id_client,
  (DATE '2026-08-01' + ((pr.id_produit + sale_no) * INTERVAL '1 day'))::date,
  ROUND((pr.quantite_produite * CASE WHEN sale_no = 1 THEN 0.35 ELSE 0.25 END)::numeric, 2),
  ROUND((3.20 + (((pr.id_produit + sale_no) % 8) * 0.35))::numeric, 2)
FROM production pr
JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
JOIN exploitation e ON e.id_exploitation = p.id_exploitation
CROSS JOIN generate_series(1, 2) AS gs(sale_no)
JOIN LATERAL (
  SELECT id_client
  FROM client c
  WHERE c.id_exploitant = e.id_exploitant
  ORDER BY c.id_client
  OFFSET ((sale_no - 1) % 2)
  LIMIT 1
) c ON true
ORDER BY pr.id_produit, sale_no;

INSERT INTO analyse_economique (id_produit, id_vente, chiffre_affaires, charges, marges)
SELECT
  pr.id_produit,
  MIN(v.id_vente),
  ROUND(COALESCE(SUM(v.quantite_vendue * v.prix_unitaire), 0)::numeric, 2),
  ROUND(COALESCE(pr.cout_production, 0)::numeric, 2),
  ROUND((COALESCE(SUM(v.quantite_vendue * v.prix_unitaire), 0) - COALESCE(pr.cout_production, 0))::numeric, 2)
FROM production pr
LEFT JOIN vente v ON v.id_produit = pr.id_produit
GROUP BY pr.id_produit, pr.cout_production
ORDER BY pr.id_produit;

INSERT INTO meteo (id_exploitation, latitude, longitude, date_mesure, temperature, humidite, precipitation, vitesse_vent, source)
SELECT
  e.id_exploitation,
  e.latitude,
  e.longitude,
  CURRENT_TIMESTAMP - (day_offset * INTERVAL '1 day'),
  ROUND((18 + (e.id_exploitation % 10) + (day_offset * 0.40))::numeric, 2),
  ROUND((45 + ((e.id_exploitation + day_offset) % 35))::numeric, 2),
  CASE WHEN day_offset % 3 = 0 THEN 1.20 ELSE 0 END,
  ROUND((6 + ((e.id_exploitation + day_offset) % 12) * 0.80)::numeric, 2),
  'Seed local'
FROM exploitation e
CROSS JOIN generate_series(0, 6) AS gs(day_offset)
ORDER BY e.id_exploitation, day_offset;

INSERT INTO chatbot (id_exploitant, date_interaction, question_utilisateur, reponse_chatbot, historique_interaction)
SELECT
  ex.id_exploitant,
  CURRENT_TIMESTAMP - (question_no * INTERVAL '2 hours'),
  CASE
    WHEN question_no = 1 THEN 'Quel est le cout total de mes operations ?'
    ELSE 'Quelle est la derniere meteo disponible pour mon exploitation ?'
  END,
  CASE
    WHEN question_no = 1 THEN 'Le cout total est calcule a partir de la main oeuvre, des equipements et des intrants.'
    ELSE 'La meteo recente est disponible via la route /meteo/exploitation/:id/latest.'
  END,
  'Interaction de test numero ' || question_no || ' pour exploitant ' || ex.id_exploitant
FROM exploitant ex
CROSS JOIN generate_series(1, 2) AS gs(question_no)
ORDER BY ex.id_exploitant, question_no;

COMMIT;

SELECT 'exploitant' AS table_name, COUNT(*) AS nombre_lignes FROM exploitant
UNION ALL SELECT 'exploitation', COUNT(*) FROM exploitation
UNION ALL SELECT 'parcelle', COUNT(*) FROM parcelle
UNION ALL SELECT 'culture', COUNT(*) FROM culture
UNION ALL SELECT 'itineraire_cultural', COUNT(*) FROM itineraire_cultural
UNION ALL SELECT 'parcelle_culture', COUNT(*) FROM parcelle_culture
UNION ALL SELECT 'plan_operatoire', COUNT(*) FROM plan_operatoire
UNION ALL SELECT 'operation_agricole', COUNT(*) FROM operation_agricole
UNION ALL SELECT 'main_oeuvre', COUNT(*) FROM main_oeuvre
UNION ALL SELECT 'operation_main_oeuvre', COUNT(*) FROM operation_main_oeuvre
UNION ALL SELECT 'fournisseur', COUNT(*) FROM fournisseur
UNION ALL SELECT 'equipement_materiel', COUNT(*) FROM equipement_materiel
UNION ALL SELECT 'operation_equipement', COUNT(*) FROM operation_equipement
UNION ALL SELECT 'stock', COUNT(*) FROM stock
UNION ALL SELECT 'semence', COUNT(*) FROM semence
UNION ALL SELECT 'fertilisant', COUNT(*) FROM fertilisant
UNION ALL SELECT 'produit_phytosanitaire', COUNT(*) FROM produit_phytosanitaire
UNION ALL SELECT 'operation_intrant', COUNT(*) FROM operation_intrant
UNION ALL SELECT 'production', COUNT(*) FROM production
UNION ALL SELECT 'client', COUNT(*) FROM client
UNION ALL SELECT 'vente', COUNT(*) FROM vente
UNION ALL SELECT 'analyse_economique', COUNT(*) FROM analyse_economique
UNION ALL SELECT 'meteo', COUNT(*) FROM meteo
UNION ALL SELECT 'chatbot', COUNT(*) FROM chatbot
ORDER BY table_name;
