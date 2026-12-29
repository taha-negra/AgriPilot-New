# Refonte de l'inscription et des parcelles

Écrit le 28/12/2026, avant les changements. Le plan a été réalisé depuis.

## Ce qui gêne aujourd'hui

- Quatre pages de texte entre les étapes, qui ne font qu'annoncer la suivante.
- Le nombre de parcelles est demandé avant de tracer (10 au maximum), puis il bloque « Continuer ».
- La superficie est demandée à la main alors que les contours la donnent. Longitude et latitude sont affichées en chiffres.
- Tracé : choix « Sélectionner / Libre » peu clair, points impossibles à déplacer ou à insérer, pas de fermeture en touchant le premier point, pas d'alerte si deux côtés se croisent. Le zoom par double touche est actif pendant le tracé.
- La vérification des formes est une page séparée.
- Les réponses non données sont préremplies avec le premier choix de la liste (`_optionOrDefault`) : « Hamri », « Goutte-à-goutte », « Cereales ».
- Rien n'est envoyé au serveur avant la toute fin : quitter la page perd les tracés.
- Si la création s'arrête après la parcelle mais avant la culture, réessayer crée un doublon (`createCompleteParcelle`).

## Nouveau parcours

Compte, puis Exploitation, puis Parcelles, avec les étapes visibles en haut. Plus de pages d'annonce.

1. **Exploitation** : une carte et un panneau. Nom, recherche de lieu, « Utiliser ma position », repère à déplacer. Ni superficie, ni nombre de parcelles.
2. **Parcelles** : une seule page, carte et panneau (à gauche sur ordinateur, en bas sur téléphone). Trois états : liste, tracé, renseignement.
   - Tracé : toucher pour poser un point, déplacer les points, insérer au milieu d'un côté, annuler, surface en direct, accroche aux coins des parcelles voisines, alerte si croisement ou recouvrement. Désactiver `doubleTapZoom`.
   - Renseignement juste après le tracé : nom, culture (recherche sans accents, saisie libre), variété, sol et irrigation en boutons, précédent cultural. Aucun choix coché d'office. Sol et irrigation repris de la parcelle précédente. « Je ne sais pas » possible pour le sol.
   - Chaque parcelle est enregistrée dès qu'elle est remplie. Autant de parcelles que voulu.
3. **Fin** : courte page avec les parcelles sur la photo satellite et le total en hectares.

## Règles à respecter

- « Ajouter une parcelle » dans l'application utilise la même page, sans les étapes.
- Entrées à relier : `register_screen`, `login_screen` (reprise), `home_screen`, `dashboard_screen`, `navigation/module_page`.
- Connexion : ne plus comparer au nombre de parcelles déclaré. Aucune parcelle, ou parcelle incomplète : ouvrir la page Parcelles.
- À la fin de l'inscription, mettre à jour `nombre_parcelle` et `superficie_exp`. Le serveur accepte une mise à jour partielle.
- `saveCompleteParcelle` doit rendre l'identifiant créé, même si la culture échoue ensuite.
- La question « bloc cultural / parcelles distinctes » est enregistrée mais n'est lue nulle part dans le serveur. À retirer du parcours en gardant les valeurs existantes : `_saveCurrentCulture` les remplace aujourd'hui par du vide.
- `ParcelDetailsScreen` ne sert plus qu'à modifier une parcelle : garder la clôture et le bilan, ajouter « Modifier le contour ».
- Supprimer une parcelle efface aussi ses opérations (`ON DELETE CASCADE` dans `database.sql`) : ne le proposer que pour une parcelle créée pendant la session, avec confirmation.
- Base réelle : aucun compte ni parcelle de test. Vérifier avec de faux services.

## Ordre de travail

1. Outil de tracé et ses tests.
2. Formulaire de parcelle et ses tests.
3. Page Exploitation, page Parcelles, page de fin.
4. Liens entre les pages, puis anciens écrans remplacés.
5. Analyse, tests, recompilation, contrôle sur ordinateur et téléphone.
