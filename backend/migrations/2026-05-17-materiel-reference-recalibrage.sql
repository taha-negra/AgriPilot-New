-- 2026-05-17 - Recalibrage des donnees de reference du materiel agricole
--
-- Avant cette migration, toutes les entrees de materiel_reference avaient des
-- valeurs uniformes (150 h/an pour outils traines, 400 h/an pour tracteurs,
-- 10 ans de duree de vie, 10 % de valeur residuelle). Ces valeurs sous-estiment
-- l'utilisation reelle de certains materiels (motopompes, moissonneuses) et
-- surestiment celle d'autres (semoirs, sous-soleuses tres saisonniers).
--
-- Le recalibrage s'appuie sur les references scientifiques suivantes :
--   - ASABE EP496.3 "Agricultural Machinery Management Data"
--   - ASABE D497.7 "Agricultural Machinery Management"
--   - FAO Agricultural Mechanization in Sub-Saharan Africa (donnees economiques)
--   - INRA / IRSTEA "Couts d'utilisation du materiel agricole"
--   - Ministere de l'Agriculture du Maroc (etudes filieres)
--
-- Pour chaque famille, on fixe :
--   - duree_vie_defaut_ans  : duree de vie economique typique (avant remplacement)
--   - heures_annuelles_suggerees : usage annuel moyen pour une exploitation
--                                  marocaine de polyculture (Saiss, 5-20 ha)
--   - taux_valeur_residuelle_defaut : valeur de revente apres duree de vie
--                                     (en fraction du prix d'achat neuf)
--   - consommation_reference_l_h : consommation horaire des materiels motorises
--                                  en utilisation moyenne (75 % puissance)

BEGIN;

-- ===========================================================================
-- TRACTEURS (sources : ASABE D497.7 table 1, INRA bareme couts machines 2022)
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 600,
  taux_valeur_residuelle_defaut = 0.15,
  consommation_reference_l_h = 6.0
WHERE nom = 'Tracteur agricole < 80 ch';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 800,
  taux_valeur_residuelle_defaut = 0.15,
  consommation_reference_l_h = 9.5
WHERE nom = 'Tracteur agricole 80-149 ch';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 1000,
  taux_valeur_residuelle_defaut = 0.15,
  consommation_reference_l_h = 14.0
WHERE nom = 'Tracteur agricole >= 150 ch';

-- ===========================================================================
-- MOTORISATION SPECIALISEE (ASABE + retours terrain Maroc)
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 8,
  heures_annuelles_suggerees = 150,
  taux_valeur_residuelle_defaut = 0.10,
  consommation_reference_l_h = 2.0
WHERE nom = 'Motoculteur';

-- Motopompes : usage intensif sur exploitation irriguee (Saiss)
-- Une motopompe diesel d'irrigation tourne 4-8 h/jour pendant la saison.
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 8,
  heures_annuelles_suggerees = 1200,
  taux_valeur_residuelle_defaut = 0.05,
  consommation_reference_l_h = 2.5
WHERE nom = 'Motopompe diesel';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 6,
  heures_annuelles_suggerees = 800,
  taux_valeur_residuelle_defaut = 0.05,
  consommation_reference_l_h = 1.8
WHERE nom = 'Motopompe essence';

-- ===========================================================================
-- TRAVAIL DU SOL (ASABE EP496.3 - outils trainés sans moteur propre)
-- Très saisonniers : 1 à 2 passages par an sur l'exploitation.
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Charrue à socs';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Charrue à disques';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 120,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Cover-crop / déchaumeur à disques';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Herse';

-- Rotavator : usure mecanique elevee (pieces tournantes), duree de vie plus courte
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Rotavator / fraise rotative';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 120,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Cultivateur / chisel';

-- Sous-soleuse : utilisation tres rare (1 fois tous les 3-5 ans)
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 20,
  heures_annuelles_suggerees = 50,
  taux_valeur_residuelle_defaut = 0.15
WHERE nom = 'Sous-soleuse';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Billonneur';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 20,
  heures_annuelles_suggerees = 60,
  taux_valeur_residuelle_defaut = 0.15
WHERE nom = 'Rouleau agricole';

-- ===========================================================================
-- SEMIS, PLANTATION, FERTILISATION (très saisonniers)
-- ===========================================================================
-- Semoir cereales : ~10-15 jours d'utilisation par an
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 60,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Semoir céréales';

-- Semoir maraicher : plus polyvalent, plusieurs cultures dans l'annee
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Semoir de précision / maraîcher';

-- Planteuse pommes de terre : usage tres saisonnier (1 fois par cycle)
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 50,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Planteuse de pommes de terre';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Repiqeuse / planteuse maraîchère';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Épandeur d''engrais';

-- ===========================================================================
-- TRAITEMENT PHYTOSANITAIRE
-- Valeur residuelle plus basse (corrosion par les produits chimiques).
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 120,
  taux_valeur_residuelle_defaut = 0.05
WHERE nom = 'Pulvérisateur porté';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 150,
  taux_valeur_residuelle_defaut = 0.05
WHERE nom = 'Pulvérisateur tracté';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.05
WHERE nom = 'Atomiseur';

-- ===========================================================================
-- RECOLTE (tres saisonnier, mais materiels chers)
-- ===========================================================================
-- Moissonneuse-batteuse : campagne de 4-6 semaines, ~8 h/jour
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 250,
  taux_valeur_residuelle_defaut = 0.15,
  consommation_reference_l_h = 17.0
WHERE nom = 'Moissonneuse-batteuse';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Arracheuse de pommes de terre';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 60,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Arracheuse d''oignon';

-- ===========================================================================
-- TRANSPORT ET ENTRETIEN
-- Remorque : tres durable, utilisation polyvalente
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 20,
  heures_annuelles_suggerees = 300,
  taux_valeur_residuelle_defaut = 0.15
WHERE nom = 'Remorque agricole';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.05
WHERE nom = 'Gyrobroyeur / broyeur';

COMMIT;
