# Rapport audit UX AgriSense - 2026-06-01

## Contexte

Cette passe fait suite a la demande de simuler l'experience utilisateur, identifier les incoherences visibles et corriger les problemes simples sans modifier le fonctionnement metier.

Le controle visuel via le navigateur integre n'a pas pu etre execute car le runtime du plugin Browser a echoue lors de l'initialisation du kernel Node. L'audit a donc ete realise par inspection du code Flutter, recherche des libelles visibles, analyse statique, tests widgets et build web.

## Problemes identifies

### Libelles d'action trop longs

Certaines actions rapides affichaient encore `Enregistrer comme realisee`, alors que le parcours utilisateur utilise maintenant l'action courte et directe `Realiser`.

Impact utilisateur :
- surcharge visuelle dans les cartes de l'accueil et de la planification ;
- libelle moins coherent avec les boutons `Modifier` et `Annuler`.

### Incoherences typographiques

Plusieurs messages visibles utilisaient des formes non accentuees ou abimees :
- `Main-d'oeuvre` ;
- `main-d oeuvre` ;
- `selectionner` ;
- `Reessayer` ;
- messages d'erreur photo sans accents.
- quelques libelles d'accueil, inscription, ventes, economie et operations affichaient encore des textes non accentues (`Meteo`, `Materiels`, `couts`, `non definie`, etc.).

Impact utilisateur :
- impression d'interface moins finalisee ;
- incoherence avec le reste de l'application en francais ;
- risque de confusion sur les formulaires metier.

## Corrections effectuees

### Accueil et planification

- Remplacement de l'action visible `Enregistrer comme realisee` par `Realiser`.
- Conservation de la logique existante : le bouton continue d'ouvrir le meme flux de realisation depuis la planification.

Fichiers :
- `agrisense_mobile_clean/lib/screens/home_screen.dart`
- `agrisense_mobile_clean/lib/screens/planning_screen.dart`

### Operation agricole

- Harmonisation des libelles autour de la main-d'oeuvre occasionnelle.
- Correction des messages de validation :
  - selection d'equipement ;
  - selection de carburant ;
  - bouton de relance.

Fichier :
- `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart`

### Main-d'oeuvre et photos

- Correction du message de categorie de main-d'oeuvre.
- Correction du message d'echec de selection de photo.
- Correction du message de fichier selectionne illisible.

Fichiers :
- `agrisense_mobile_clean/lib/screens/main_oeuvre_screen.dart`
- `agrisense_mobile_clean/lib/services/photo_picker.dart`

### Parcours d'inscription, accueil, economie et ventes

- Correction du message final d'inscription.
- Correction des libelles rapides `Meteo` et `Materiels`.
- Correction des textes visibles autour des couts, ventes, source parcelle et roles de main-d'oeuvre.

Fichiers :
- `agrisense_mobile_clean/lib/screens/onboarding_step_screen.dart`
- `agrisense_mobile_clean/lib/screens/home_screen.dart`
- `agrisense_mobile_clean/lib/screens/economic_management_screen.dart`
- `agrisense_mobile_clean/lib/screens/sales_screen.dart`
- `agrisense_mobile_clean/lib/screens/login_screen.dart`
- `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart`
- `agrisense_mobile_clean/lib/screens/main_oeuvre_screen.dart`

### Navigation et profil

- Les ecrans meteo consultes depuis `voir plus` disposent bien d'un bouton retour.
- Les ecrans meteo secondaires conservent le bouton profil en haut.
- Les ecrans economie, ventes et operations consultes pendant cette passe conservent un retour ou une barre d'application avec profil.

## Controle des occurrences restantes

Recherche effectuee dans `lib` et `test` sur les anciennes chaines :
- `Enregistrer comme realisee`
- `Main-d'oeuvre`
- `main-d oeuvre`
- `selectionner`
- `Reessayer`
- `Echec de la selection`
- `fichier selectionne`

Resultat :
- aucune ancienne chaine visible ciblee restante dans les ecrans ;
- les occurrences restantes de `equipements_lignes` sont des noms de champs API, pas du texte utilisateur ;
- seules des occurrences dans les noms de tests contiennent encore `Reessayer`, sans impact sur l'interface.

## Validations executees

Depuis `agrisense_mobile_clean` :

- `dart format lib/screens/home_screen.dart lib/screens/planning_screen.dart lib/screens/agricultural_operation_entry_screen.dart lib/screens/main_oeuvre_screen.dart lib/services/photo_picker.dart lib/screens/onboarding_step_screen.dart lib/screens/economic_management_screen.dart lib/screens/sales_screen.dart lib/screens/login_screen.dart`
  - resultat : succes, aucun changement supplementaire.

- `flutter analyze`
  - resultat : succes, aucune erreur.

- `flutter test`
  - resultat : succes, tous les tests passent.

- `flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002`
  - resultat : succes, build genere dans `build/web`.

## Points restant a verifier visuellement

Lorsque le navigateur integre sera disponible, il faudra refaire une passe manuelle sur :
- densite des cartes sur l'accueil ;
- espacement des boutons rapides `Realiser / Modifier / Annuler` ;
- lisibilite du formulaire d'operation sur petit ecran ;
- retour depuis la page meteo detaillee ;
- navigation entre parcelles dans les sections qui utilisent des fleches.

## Conclusion

Les corrections appliquees sont limitees, sures et sans changement de logique metier. Elles ameliorent la coherence UX, les libelles visibles et la lisibilite des actions principales tout en conservant les flux existants.
