# 🔍 Rapport d'Audit Complet — AgriSense
**Date :** 2026-05-25
**Audité :** Frontend Flutter + Backend NestJS + Base PostgreSQL

---

## 📊 Scoring Global

| Couche | Score | Verdict |
|--------|-------|---------|
| **UI/UX Flutter** | 5.5 / 10 | Base solide, dette visuelle et écrans monolithiques |
| **Backend NestJS** | 4.5 / 10 | Fonctionnel mais failles de sécurité critiques, pas de tests |
| **Base de données** | 5.5 / 10 | Schéma cohérent mais garde-fous métier insuffisants |
| **Moyenne globale** | **5.2 / 10** | **Prototype avancé — pas prêt pour production** |

---

## 🚨 TOP 10 — Problèmes Cross-Cutting Critiques

Ces problèmes touchent plusieurs couches simultanément et doivent être traités en priorité absolue.

### 1. L'API est entièrement publique (FAILLE CRITIQUE)
- **Backend** : `JwtAuthGuard` retourne `true` si le header est absent (`common/auth/jwt-auth.guard.ts:26`)
- **Backend** : Aucun `@UseGuards(JwtAuthGuard)` sur les contrôleurs
- **Frontend** : Le JWT est stocké dans `flutter_secure_storage` mais **jamais envoyé dans les headers HTTP**
- **Impact** : N'importe qui peut appeler n'importe quel endpoint. Les données de n'importe quel exploitant sont accessibles.

### 2. Pas de validation des entrées utilisateur
- **Backend** : `ValidationPipe` global sans `whitelist/transform/forbidNonWhitelisted` (`main.ts:21`)
- **Backend** : `CreateOperationDto` (265 lignes) a **zéro** décorateur `class-validator`
- **Base** : Aucun `CHECK` sur les types énumérés (`stock.type_stock_intrant` = VARCHAR libre)
- **Impact** : Injection de données invalides, corruption du schéma, comportements imprévisibles.

### 3. Gestion des erreurs incohérente entre backend et frontend
- **Backend** : Les services retournent `{ message: "Introuvable" }` avec HTTP 200 au lieu de `throw new NotFoundException()`
- **Frontend** : Le client ne peut pas distinguer succès et erreur sur certains endpoints
- **Base** : Pas de trigger pour recalculer `operation_agricole.cout_total_operation` quand les lignes changent
- **Impact** : Bugs silencieux, données incohérentes, UX frustrante.

### 4. Écrans / Services monolithiques
- **Frontend** : `planning_screen.dart` = 8 954 lignes, `agricultural_operation_entry_screen.dart` = 7 412 lignes
- **Backend** : `operation.service.ts` = 2 676 lignes, `plan.service.ts` = 2 085 lignes, `stock.service.ts` = 1 759 lignes
- **Impact** : Impossible à maintenir, review inefficace, risque de régression élevé.

### 5. Raw SQL total — aucune entité TypeORM
- **Backend** : 100% des accès DB passent par `DataSource.query()`. `@nestjs/typeorm` est importé mais inutilisé.
- **Base** : Le code TypeScript recrée des tables (`ensureIntrantStockArchitecture`) avec **moins de contraintes** que `database.sql`
- **Impact** : Drift de schéma, maintenance manuelle, risque d'incohérence entre code et base.

### 6. Stocks et coûts — pas de garantie d'intégrité
- **Base** : Aucun `CHECK (quantite_stock >= 0)` — stock négatif possible
- **Base** : Aucun `CHECK (cout_total_operation >= 0)` — coût négatif possible
- **Base** : `operation_agricole.cout_total_operation` est dénormalisé (somme des lignes) sans trigger
- **Backend** : La modification d'opération ajuste les mouvements de stock mais pas de logique de delta robuste
- **Impact** : Données économiques fausses — critique pour un PFE de gestion.

### 7. Absence quasi totale de tests
- **Frontend** : 29 tests (tous passent) mais uniquement sur des helpers/widgets, aucun test d'écran
- **Backend** : 3 tests unitaires + 2 E2E pour 30+ modules et des milliers de lignes de logique métier
- **Impact** : Impossible de refactoriser sans risque. Toute modification est manuelle et fragile.

### 8. Navigation Flutter brisée
- **Frontend** : `pushAndRemoveUntil((route) => false)` dans `main_navigation.dart:44` détruit toute la stack
- **Frontend** : Le bouton retour Android quitte l'app au lieu de remonter
- **Frontend** : Pas de `PopScope` sur les formulaires de saisie
- **Impact** : UX frustrante, perte de données possible.

### 9. Cohérence visuelle — 308 couleurs hardcodées
- **Frontend** : 308 occurrences de `Color(0xFF...)` hors `app_colors.dart`
- **Frontend** : 321 `BorderRadius` avec 17 valeurs différentes (2 à 24 px)
- **Frontend** : 504 `TextStyle(` inline, `AppTextStyles` existe mais est sous-utilisé
- **Impact** : Apparence "bricolée", impossible de faire un thème cohérent.

### 10. Configuration et secrets dangereux
- **Backend** : `JWT_SECRET` a une valeur par défaut faible (`dev-secret-agrisense-pfe-local-only-change-in-prod`)
- **Backend** : `DB_PASSWORD` a une valeur par défaut (`01102003`)
- **Backend** : `app.enableCors()` sans restriction d'origine
- **Backend** : Pas de rate limiting — login exposé au brute-force
- **Impact** : Failles de sécurité évidentes pour tout déploiement public.

---

## 📋 Matrice de Priorité Unifiée

| # | Problème | Couches | Risque | Effort |
|---|----------|---------|--------|--------|
| **P0** | Sécuriser l'authentification (guard strict + headers Flutter) | Backend + Frontend | 🔴 Critique | Moyen |
| **P0** | Restreindre CORS + rate limiting + secrets | Backend | 🔴 Critique | Faible |
| **P0** | Activer ValidationPipe (whitelist/transform) | Backend | 🔴 Critique | Faible |
| **P0** | Remplacer `{ message: ... }` par `throw` HTTP | Backend | 🔴 Critique | Moyen |
| **P0** | Ajouter CHECK métier en base (stocks, coûts, dates) | DB | 🔴 Critique | Faible |
| **P1** | Corriger navigation Flutter (stack destruction) | Frontend | 🟠 Haut | Moyen |
| **P1** | Ajouter SafeArea + touch targets 48dp | Frontend | 🟠 Haut | Faible |
| **P1** | Harmoniser couleurs/BorderRadius/TextStyles | Frontend | 🟠 Haut | Moyen |
| **P1** | Ajouter ParseIntPipe + pagination backend | Backend | 🟠 Haut | Moyen |
| **P1** | Ajouter FK manquantes + index de filtre métier | DB | 🟠 Haut | Faible |
| **P2** | Extraire widgets des écrans monolithiques | Frontend | 🟡 Moyen | Élevé |
| **P2** | Refactoriser services monolithiques en repositories | Backend | 🟡 Moyen | Élevé |
| **P2** | Harmoniser `ensureIntrantStockArchitecture` avec `database.sql` | Backend + DB | 🟡 Moyen | Moyen |
| **P2** | Ajouter tests unitaires backend (services critiques) | Backend | 🟡 Moyen | Élevé |
| **P3** | Créer widgets manquants (AgriAppBar, AgriTextField, AgriBottomSheet) | Frontend | 🟢 Bas | Moyen |
| **P3** | Responsive : adapter maxWidth selon breakpoints | Frontend | 🟢 Bas | Moyen |
| **P3** | Table d'audit + RLS + chiffrement pgcrypto | DB | 🟢 Bas | Élevé |

---

## 🔗 Dépendances entre couches

```
┌─────────────────────────────────────────────────────────────────┐
│  FRONTEND FLUTTER                                               │
│  • Envoi JWT dans les headers ← bloqué par backend (guard)      │
│  • Cohérence visuelle ← dépend du design system                 │
│  • Navigation fixe ← indépendant                                │
│  • Responsive / SafeArea ← indépendant                          │
└──────────────────────────┬──────────────────────────────────────┘
                           │ API REST
┌──────────────────────────▼──────────────────────────────────────┐
│  BACKEND NESTJS                                                 │
│  • Auth Guard strict ← doit être fait AVANT tout                │
│  • ValidationPipe ← doit être fait AVANT les DTOs               │
│  • DTOs avec class-validator ← dépend du pipe                   │
│  • Throw exceptions ← indépendant                               │
│  • Pagination / ParseIntPipe ← indépendant                      │
│  • Refactor services ← long terme                               │
└──────────────────────────┬──────────────────────────────────────┘
                           │ SQL
┌──────────────────────────▼──────────────────────────────────────┐
│  BASE DE DONNÉES                                                │
│  • CHECK métier ← indépendant, haute valeur/effort              │
│  • FK manquantes ← indépendant                                  │
│  • Index de filtre ← indépendant                                │
│  • Audit trail ← long terme                                     │
│  • Vue stock calculée ← dépend du backend                       │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🎯 Recommandations par phase

### Phase 1 — Sécurité & Stabilité (1-2 jours)
1. Corriger `JwtAuthGuard` (`return false` si pas de token)
2. Ajouter `@UseGuards(JwtAuthGuard)` sur tous les controllers (sauf auth)
3. Envoyer le JWT dans les headers HTTP depuis Flutter
4. Restreindre CORS et ajouter rate limiting
5. Activer `ValidationPipe` avec `whitelist: true, transform: true`
6. Ajouter les CHECK métier en base (stocks, coûts, dates)
7. Remplacer les retours `{ message: ... }` par des `throw`

### Phase 2 — Cohérence & UX (2-3 jours)
1. Corriger navigation Flutter (IndexedStack ou Navigator nested)
2. Ajouter SafeArea + touch targets
3. Harmoniser couleurs/BorderRadius/TextStyles via `AppColors`, `AppSpacing`, `AppTextStyles`
4. Ajouter `ParseIntPipe` + pagination backend
5. Ajouter FK manquantes et index de performance

### Phase 3 — Refactoring (1-2 semaines)
1. Extraire widgets des écrans monolithiques Flutter
2. Refactoriser services backend en repositories/services spécialisés
3. Harmoniser `ensureIntrantStockArchitecture` avec `database.sql`
4. Ajouter tests unitaires backend sur les flux critiques (stock, coûts)
5. Créer widgets réutilisables Flutter manquants

### Phase 4 — Production (long terme)
1. Table d'audit `audit_log`
2. Row Level Security PostgreSQL
3. Chiffrement des données sensibles (CNSS, téléphones)
4. Vue matérialisée `v_stock_quantite`
5. Tests E2E complets

---

## 📁 Fichiers critiques à surveiller

| Fichier | Lignes | Risque |
|---------|--------|--------|
| `agrisense_mobile_clean/lib/screens/planning_screen.dart` | ~8 954 | Trop gros, maintenance impossible |
| `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart` | ~7 412 | Trop gros |
| `agrisense_backend/src/operation/operation.service.ts` | ~2 676 | Raw SQL monolithique |
| `agrisense_backend/src/plan/plan.service.ts` | ~2 085 | Raw SQL monolithique |
| `agrisense_backend/src/stock/stock.service.ts` | ~1 759 | Raw SQL monolithique |
| `agrisense_backend/src/common/auth/jwt-auth.guard.ts` | ~30 | **Faille critique** |
| `agrisense_backend/src/main.ts` | ~30 | Config sécurité |
| `agrisense_backend/database.sql` | ~600 | Schéma de référence |
| `agrisense_backend/src/common/intrant-stock.ts` | ~210 | Divergence schéma |

---

## ✅ Ce qui fonctionne bien (ne pas casser)

- **Logique métier backend** : calculs de coûts, planification agronomique, imputation ABC sont bien pensés
- **Transactions SQL** : les flux critiques (stock, opérations) utilisent `DataSource.transaction`
- **Snapshots historiques** : les tables d'opération conservent les tarifs/noms au moment T
- **Design system Flutter initial** : `AppColors`, `AppTextStyles`, `AppSpacing` existent
- **Bottom nav Flutter** : `AppBottomNav` est bien conçu
- **PostGIS** : géométries des parcelles bien gérées avec triggers
- **Migrations idempotentes** : `IF NOT EXISTS` permet de rejouer sans risque

---

*Rapport généré par audit automatisé cross-couche le 2026-05-25.*
