# Rapport d'audit complet AgriSense

**Date :** 2026-05-31  
**Scope :** Frontend Flutter + Backend NestJS + Base PostgreSQL + APIs + Cohérence métier  
**Méthode :** Lecture ciblée du code source, grep structuré, analyse des flows critiques  

---

## 1. Résumé exécutif

### Ce qui fonctionne bien
- **Navigation** : centralisée via `MainNavigationScreen` + `IndexedStack` (corrigée en session précédente).
- **Coûts opération** : calculs corrigés (main-d'œuvre permanente incluse, carburant isolé, fuel hors-stock supporté).
- **Snapshots** : les opérations enregistrent bien les snapshots historiques (prix intrant, coût horaire équipement, tarif main-d'œuvre).
- **Stock** : le backend vérifie le stock disponible avant de valider une consommation d'intrant ou de carburant.
- **Ventes** : snapshots `culture_snapshot`, `produit_vendu_snapshot`, `montant_total_recu_mad` présents.
- **Variété-culture semence** : câblage backend corrigé (`SemenceService` expose `variete` et `culture_associee`).
- **Builds** : `flutter analyze` = 0 erreur ; `npm run typecheck` = 0 erreur ; `npm run build` OK.

### Problèmes critiques détectés (P0)

| # | Problème | Impact |
|---|---|---|
| P0-1 | **Listes de sélection sans recherche** dans les formulaires d'opération, vente, planification et équipement. Sur mobile avec +30 parcelles ou +50 intrants, la sélection devient impraticable. | Blocage UX majeur |
| P0-2 | **Pas d'option "Autre"** dans les listes d'intrants, carburants et équipements permanents. L'utilisateur est bloqué si l'article n'existe pas encore en stock. | Blocage fonctionnel |
| P0-3 | **Stock négatif possible côté backend** : `recordIntrantStockMovement` fait `UPDATE stock SET quantite_stock = COALESCE(quantite_stock, 0) + $1` sans vérifier que le résultat reste >= 0. Le flow opération est protégé, mais un appel direct à l'API stock ou une race condition peut créer un stock négatif. | Risque données |

### Problèmes importants (P1)

| # | Problème | Impact |
|---|---|---|
| P1-1 | **Sections manquantes** dans les listes : pas de distinction "Recommandés / Tous / Indisponibles / Autre". Les éléments indisponibles (stock nul, équipement en panne) sont soit cachés soit mélangés sans avertissement. | Confusion utilisateur |
| P1-2 | **Recommandations contextuelles absentes** : lors d'une fertilisation, les engrais ne sont pas proposés en haut de liste ; lors d'un semis, les semences ne sont pas priorisées. | Perte de temps |
| P1-3 | **Pas de `CHECK` constraint** `quantite_stock >= 0` en base de données. | Risque intégrité |
| P1-4 | **Équipements inactifs/en panne** : aucun avertissement visible dans le formulaire d'opération si un équipement permanent inactif est sélectionné (la liste ne filtre que par `id_exploitation` dans `syncEquipements`, mais le frontend filtre peut-être différemment). | Coût incohérent |
| P1-5 | **Tests backend quasi inexistants** (0 tests unitaires, 2 e2e). Toute modification future est à haut risque de régression. | Dette technique |

### Améliorations (P2)
- UX des dropdowns mobile (bottom sheet searchable au lieu de `DropdownButtonFormField` natif).
- Affichage du stock actuel, prix et statut dans toutes les listes.
- Message explicite quand une liste est vide.
- Regroupement des intrants par catégorie.

---

## 2. Tableau d'audit détaillé

| Module | Frontend | Backend | DB | Problème détecté | Gravité | Correction proposée |
|---|---|---|---|---|---|---|
| **Opérations agricoles — Intrant** | `_IntrantCostSheet` : `DropdownButtonFormField` natif sans recherche. Items filtrés par `stockQuantity > 0` dans le parent (indisponibles cachés). Pas d'option "Autre". | `syncIntrants` valide le stock avant mouvement. Snapshots OK. | `mouvement_stock_intrant` OK. | Liste non searchable, indisponibles invisibles, pas d'"Autre". | P0 | Remplacer par `SmartSelectionSheet` avec recherche, sections Recommandés/Tous/Indisponibles/Autre. |
| **Opérations agricoles — Équipement** | `_EquipmentCostSheet` : dropdown natif pour équipements permanents et matériels loués. Pas de recherche. | `syncEquipementLines` gère fuel et opérateur. `syncEquipements` legacy encore présent mais protégé par fallback. | `operation_equipement` OK. | Équipements inactifs potentiellement listés sans warning. Pas d'"Autre" pour permanent. | P1 | Ajouter recherche + statut + option "Autre" avec message. |
| **Opérations agricoles — Carburant** | `_EquipmentCostSheet` : dropdown carburant sans recherche. | Valide stock carburant avant usage (l. 1882). | `carburant_stock` OK. | Pas d'"Autre" carburant (logique métier : doit exister en stock). | P1 | Garder le blocage mais afficher clairement "Aucun carburant disponible" + lien vers achat. |
| **Opérations agricoles — Main-d'œuvre** | `_LaborCostSheet` : saisie libre sans liste préétablie d'ouvriers enregistrés. | `syncMainOeuvre` enregistre snapshots. | `operation_main_oeuvre` OK. | Pas de liste d'ouvriers enregistrés à sélectionner. Saisie manuelle uniquement. | P1 | Ajouter une liste des ouvriers enregistrés avec recherche + option "Autre occasionnel". |
| **Opérations agricoles — Parcelle** | `DropdownButtonFormField` pour parcelle dans le formulaire opération. | `parcelle.service.ts` OK. | `parcelle` OK. | Pas de recherche sur les parcelles. Indisponibles (inactives) filtrées ou non ? | P1 | Ajouter recherche + statut + sections. |
| **Ventes — Parcelle / Produit** | `SalesScreen` : `DropdownButtonFormField` simple pour parcelle et produit. Pas de recherche. | `vente.service.ts` : snapshots OK, COALESCE sur montant_total. | `vente` OK. | Liste non searchable. Pas d'avertissement si quantité vendue > récolte. | P1 | Ajouter recherche + warning si dépassement récolte. |
| **Planification — Type opération** | `PlanningScreen` : multiples modals et dropdowns natifs. | `plan.service.ts` OK. | `operation_planifiee` OK. | Pas de recherche dans les listes de types d'opération. Recommandations absentes. | P1 | Ajouter recherche + recommandations par culture. |
| **Stock — Achat** | `IntrantsStockScreen` : formulaire d'achat avec dropdowns natifs. | `stock.service.ts` : `createIntrantPurchase` robuste. | `mouvement_stock_intrant` OK. | Pas de recherche fournisseur. Pas de recherche article existant. | P2 | Ajouter recherche fournisseur et article. |
| **Stock — Négatif** | Front : warning si quantité > stock. | `recordIntrantStockMovement` : UPDATE sans vérifier résultat >= 0. | Pas de `CHECK quantite_stock >= 0`. | Stock négatif possible par API directe ou race condition. | P0 | Ajouter `CHECK` DB + validation backend avant UPDATE. |
| **Équipements — Liste** | `EquipmentScreen` : bottom sheet avec liste de référence matérielle. | `equipement.service.ts` OK. | `equipement_materiel` OK. | Pas de recherche dans la liste des matériels de référence. | P2 | Ajouter champ de recherche. |
| **Main-d'œuvre — Liste** | `MainOeuvreScreen` : liste des ouvriers sans recherche. | `main-oeuvre.service.ts` OK. | `main_oeuvre` OK. | Pas de recherche. Pas de filtre actif/inactif visible. | P2 | Ajouter recherche + badge statut. |
| **Gestion économique — Filtres** | `EconomicManagementScreen` : navigation vers sous-écrans. Pas de listes complexes ici. | `analyse-economique.service.ts` : logique complexe mais structurée. | `imputation_main_oeuvre_permanente` OK. | Pas de problème critique. | — | — |
| **Marges** | `MarginsScreen` : dropdown parcelle. Pas de recherche. | `production.service.ts` : recalcule coût via `calculateProductionCostWithDataSource`. | `production` OK. | Pas de recherche parcelle. Division par zéro protégée. | P2 | Ajouter recherche parcelle. |
| **Coûts — Cohérence** | Front affiche 5 catégories de coûts. | `costs.ts` : total inclut main-d'œuvre permanente. Snapshots préservés. | OK. | Coûts corrigés en session précédente. | — | ✅ Déjà corrigé. |
| **Base de données — Intégrité** | — | — | Pas de `CHECK` sur stock >= 0, pas de `CHECK` sur montants >= 0 dans plusieurs tables. | Risque données invalides. | P1 | Ajouter contraintes `CHECK` via migration. |
| **Tests** | 8 tests Flutter (29/29 passent). | 0 tests unitaires, 2 e2e. | — | Très faible couverture. | P1 | Ajouter tests unitaires backend critiques (stock, coûts). |

---

## 3. Plan de correction proposé

### Phase 1 — P0 (Bloquants / Risque données)

1. **Ajouter `CHECK quantite_stock >= 0`** sur la table `stock` via migration.
2. **Ajouter validation backend** dans `recordIntrantStockMovement` : rejeter le mouvement si `quantite_stock + stockDelta < 0`.
3. **Créer un composant `SmartSelectionSheet` réutilisable** avec :
   - Champ de recherche en temps réel (filtrage local côté Flutter).
   - Section "Recommandés" (triés par pertinence).
   - Section "Tous les résultats".
   - Section "Indisponibles" (stock nul, inactif) avec raison.
   - Option "Autre" avec saisie libre et avertissement.
4. **Remplacer les listes critiques** par `SmartSelectionSheet` :
   - `_IntrantCostSheet` (intrants)
   - `_EquipmentCostSheet` (équipements permanents + loués)
   - `_LaborCostSheet` (main-d'œuvre)
   - Formulaire opération : sélection de parcelle
   - `SalesScreen` : sélection de parcelle / produit

### Phase 2 — P1 (Important / UX)

5. **Logique de recommandation** dans `SmartSelectionSheet` :
   - Intrant : prioriser selon catégorie d'opération (fertilisation → engrais, semis → semences).
   - Équipement : prioriser selon type d'opération.
   - Parcelle : prioriser actives avec culture en cours.
6. **Afficher les infos utiles** dans chaque item (stock, prix, unité, statut).
7. **Avertissements clairs** :
   - Stock insuffisant → rouge + texte explicite.
   - Équipement inactif → orange + "Inactif".
   - "Autre" intrant → jaune + "Cet intrant n'existe pas en stock : pas de sortie de stock automatique."
8. **Ajouter `CHECK` sur montants >= 0** dans les tables économiques (`operation_main_oeuvre.cout_total`, `vente.montant_total_recu_mad`, etc.).
9. **Ajouter tests unitaires backend** pour `stock.service.ts` (mouvements, stock négatif) et `costs.ts`.

### Phase 3 — P2 (Optimisation)

10. **Recherche fournisseur** dans le formulaire d'achat stock.
11. **Recherche dans les listes de référence** (matériels, types d'opération).
12. **Regroupement par catégorie** dans les listes d'intrants.

---

## 4. Parcours manuels à tester après correction

1. Créer une parcelle.
2. Associer une culture.
3. Planifier une opération.
4. Enregistrer une opération réalisée avec intrant (vérifier stock déduit).
5. Enregistrer une opération avec équipement loué + fuel hors stock.
6. Enregistrer une vente.
7. Vérifier les marges.
8. Naviguer entre les modules.
9. Tester cas d'erreur : stock insuffisant, quantité négative, équipement inactif.
10. Vérifier que `flutter analyze` et `npm run typecheck` passent.

---

## 5. Livrables attendus

- Fichiers modifiés : composants Flutter, services backend, migrations SQL.
- Rapport de tests : `flutter analyze`, `flutter test`, `npm run typecheck`, `npm run build`.
- Documentation des nouveaux composants `SmartSelectionSheet`.
