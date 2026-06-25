# Rapport d'audit dynamique AgriSense

**Date :** 2026-05-31  
**Méthode :** Tests API end-to-end + lecture code source ciblée  
**Environnement :** Backend localhost:3002, Frontend build web localhost:5556  
**Compte test :** audit.test@agrisense.test / Audit1234!  
**Exploitation test :** id=59 "Audit Test Farm"  

---

## 1. Parcours testés et résultats

### 1.1 Authentification & CRUD exploitation
| Test | Résultat | Note |
|---|---|---|
| Création exploitant | ✅ OK | id=51 |
| Login | ✅ OK | Token JWT reçu |
| Création exploitation | ✅ OK | id=59 |

### 1.2 Stocks & intrants
| Test | Résultat | Note |
|---|---|---|
| Seed demo stock | ✅ OK | 4 intrants créés (fertilisants, phyto, semence) |
| Stock initial Ammonitrate | ✅ OK | 330 kg |
| Création opération avec 50 kg | ✅ OK | Stock passe à 280 kg |
| Coût intrant calculé | ✅ OK | 50 × 4.65 = 232.5 MAD |

### 1.3 Parcelles & cultures
| Test | Résultat | Note |
|---|---|---|
| Création parcelle | ✅ OK | id=179, 2.5 ha |
| Création parcelle-culture | ✅ OK | id=174, Pomme de terre Désirée |

### 1.4 Opérations agricoles
| Test | Résultat | Note |
|---|---|---|
| Création opération fertilisation | ✅ OK | id=626, coût 232.5 MAD |
| Snapshots intrant | ✅ OK | nom_intrant_snapshot, prix_unitaire_pondere_snapshot enregistrés |
| Dose par ha calculée | ✅ OK | 20 kg/ha |

### 1.5 Récoltes & lots
| Test | Résultat | Note |
|---|---|---|
| Création récolte | ✅ OK | id=48, 1000 kg |
| Lot auto-créé | ✅ OK | id=47, POM-2026-001, snapshots culture/variete OK |

### 1.6 Ventes
| Test | Résultat | Note |
|---|---|---|
| Création vente 500 kg | ✅ OK | id=57, montant 1750 MAD |
| Lot mis à jour | ✅ OK | 500 kg restants, statut "partiellement_vendu" |

---

## 2. Bugs critiques découverts (P0)

### P0-1 : Les opérations sans planification ne comptent pas dans les coûts de production
**Observation :**
- Opération 626 créée directement (sans `id_plan`).
- Coût de l'opération = 232.5 MAD (correct).
- Production 34 créée ensuite.
- `calculateProductionCostWithDataSource` retourne `cout_production = 0`.

**Racine :**
```sql
-- costs.ts ligne ~200
WITH operations AS (
  SELECT oa.id_operation
  FROM operation_agricole oa
  JOIN plan_operatoire po ON po.id_plan = oa.id_plan
  WHERE po.id_parcelle_culture = $1
)
```
Seules les opérations liées à un plan sont prises en compte. Les opérations créées directement (`id_plan IS NULL`) sont ignorées.

**Impact :** Toutes les marges et analyses économiques sont faussées si l'utilisateur crée des opérations sans planification préalable.

**Correction :** Inclure aussi les opérations ayant `id_parcelle` correspondant à la `parcelle_culture`, même sans `id_plan`.

---

### P0-2 : Les ventes par lot de récolte ne comptent pas dans le chiffre d'affaires
**Observation :**
- Vente 57 créée avec `id_lot_recolte=47`.
- `id_produit` de la vente = `null`.
- `calculateEconomicAnalysisForProductionWithDataSource` calcule le CA avec :
```sql
SELECT SUM(quantite_vendue * prix_unitaire)
FROM vente
WHERE id_produit = $1
```
- Résultat : `chiffre_affaires = 0`.

**Impact :** Toutes les ventes basées sur des lots de récolte (flow normal de l'app) ne sont pas comptabilisées dans les marges. Les marges affichent toujours 0 ou des valeurs négatives fausses.

**Correction :** Modifier la requête pour aussi prendre en compte les ventes liées à la `parcelle_culture` ou au `lot_recolte` associé à la production.

---

### P0-3 : Message d'erreur trompeur sur la vente
**Observation :**
- Si `montant_total_recu_mad` est manquant dans le DTO vente, le backend renvoie :
  `"Le montant total recu ne peut pas etre negatif."`
- Alors que le problème est : le champ est obligatoire.

**Racine :** `VenteService.nonNegativeNumber(null, "Le montant total recu ne peut pas etre negatif.")` lance l'erreur car `parsed === null`.

**Correction :** Utiliser `positiveNumber` au lieu de `nonNegativeNumber` si le montant est obligatoire, ou changer le message d'erreur.

---

### P0-4 : Stock négatif possible par appel direct API
**Observation :**
- `recordIntrantStockMovement` dans `intrant-stock.ts` fait :
```sql
UPDATE stock SET quantite_stock = COALESCE(quantite_stock, 0) + $1
```
- Sans vérifier que le résultat final est >= 0.
- Le flow opération est protégé (`available < requested` → erreur), mais un appel direct à l'API stock ou une race condition peut créer un stock négatif.

**Correction :** Ajouter `CHECK (quantite_stock >= 0)` en DB + validation backend avant UPDATE.

---

## 3. Problèmes importants (P1)

### P1-1 : Listes de sélection sans recherche
**Fichiers concernés :**
- `agricultural_operation_entry_screen.dart` : `_IntrantCostSheet`, `_EquipmentCostSheet`, `_LaborCostSheet` utilisent des `DropdownButtonFormField` natifs.
- `sales_screen.dart` : dropdown parcelle/produit natif.
- `planning_screen.dart` : modals et dropdowns sans recherche textuelle.

**Impact :** Dès qu'il y a plus de 10 éléments, la sélection devient impraticable sur mobile.

### P1-2 : Pas d'option "Autre"
- Intrant : l'utilisateur est bloqué si l'article n'existe pas en stock.
- Équipement permanent : pas d'option "Autre" (logique : doit exister en base).
- Équipement loué : saisie libre existe (OK).

### P1-3 : Pas de `CHECK` constraints DB
- `stock.quantite_stock` peut être négatif.
- `vente.montant_total_recu_mad` peut être négatif.
- `operation_main_oeuvre.cout_total` peut être négatif.

### P1-4 : Production non auto-créée avec la récolte
- L'utilisateur doit créer manuellement une `production` après la récolte pour voir les marges.
- Ce n'est pas intuitif.

---

## 4. Points positifs confirmés

1. **Snapshots historiques** : parfaitement fonctionnels. Les opérations conservent les prix au moment de l'utilisation.
2. **Déduction stock** : fonctionne correctement lors des opérations.
3. **Mise à jour lot** : fonctionne correctement lors des ventes.
4. **Coût opération** : calculé correctement (232.5 MAD validé).
5. **Builds** : backend et frontend compilent sans erreur.

---

## 5. Plan de correction priorisé

### Phase 1 — P0 (données fausses)
1. **Corriger `calculateProductionCostWithDataSource`** pour inclure les opérations sans plan (`id_plan IS NULL` mais `id_parcelle` correspondant).
2. **Corriger `calculateEconomicAnalysisForProductionWithDataSource`** pour inclure les ventes par `id_lot_recolte` / `id_parcelle_culture` même sans `id_produit`.
3. **Corriger le message d'erreur vente** : "Le montant total recu est obligatoire."
4. **Ajouter `CHECK (quantite_stock >= 0)`** sur `stock` + validation backend.

### Phase 2 — P1 (UX)
5. Créer `SmartSelectionSheet` réutilisable avec recherche + sections.
6. Remplacer les dropdowns critiques dans les formulaires.
7. Ajouter option "Autre" avec avertissements.

### Phase 3 — P2 (optimisation)
8. Auto-créer une `production` lors de la récolte si aucune n'existe.
9. Ajouter `CHECK` sur les montants >= 0.

---

## 6. Tests à refaire après correction

1. Créer opération directe (sans plan) → vérifier que `cout_production` > 0.
2. Créer vente par lot → vérifier que `chiffre_affaires` > 0.
3. Vérifier marge = CA - charges (doit être correct).
4. Tenter stock négatif via API → doit être rejeté.
5. flutter analyze / npm run typecheck.
