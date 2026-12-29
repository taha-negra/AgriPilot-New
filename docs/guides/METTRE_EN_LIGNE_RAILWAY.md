# Mettre AgriPilot en ligne avec Railway

À la fin, l'application a une adresse du type `https://agripilot-….up.railway.app`, à mettre dans
une publication LinkedIn. La base de données ne bouge pas : elle reste chez Neon.

Comptez une demi-heure. Railway construit l'application à partir du dépôt GitHub : les derniers
changements doivent donc y être envoyés.

## Le prix

| Période | Ce qui se passe |
|---|---|
| Les 30 premiers jours | Gratuit, sans carte bancaire (5 $ offerts). L'application répond tout de suite. |
| Ensuite, offre **Free** | Gratuit. L'application s'endort sans visite : la première ouverture est plus lente. |
| Ensuite, offre **Hobby** | 5 $ par mois. L'application reste éveillée. |

Après les 30 jours, l'application s'arrête tant que vous n'avez pas choisi une offre. **Publiez donc
sur LinkedIn peu après la mise en ligne**, pas trois semaines plus tard.

## 1. Créer le compte Railway

1. Ouvrez [railway.com](https://railway.com) et connectez-vous **avec votre compte GitHub**.
2. Ouvrez [railway.com/verify](https://railway.com/verify) et suivez la vérification du compte.
   Sans elle, Railway limite l'accès à Internet : l'application ne pourrait pas joindre la base, la
   météo et l'assistant.

## 2. Créer le projet

1. Cliquez sur **New Project**, puis choisissez le dépôt GitHub `AgriPilot-New`. Railway demande
   l'autorisation de le lire : vous pouvez la donner pour ce seul dépôt.
2. Railway trouve tout seul le fichier `Dockerfile` à la racine. Il n'y a pas de dossier à indiquer.
3. S'il commence à construire tout de suite, l'essai échouera : il manque encore les réglages.
   C'est normal.

## 3. Coller les réglages secrets

1. Sur votre ordinateur, ouvrez PowerShell dans le dossier du projet et lancez :

   ```powershell
   node backend/scripts/variables-railway.js
   ```

   Les réglages sont copiés depuis `backend/.env`. Rien ne s'affiche et rien n'est envoyé.
2. Dans Railway, ouvrez le service, onglet **Variables**, puis **RAW Editor**.
3. Collez (Ctrl + V) et enregistrez.
4. Copiez ensuite n'importe quel autre texte, pour vider le presse-papiers.

| Réglage | À quoi il sert |
|---|---|
| `DATABASE_URL` | Joindre la base Neon |
| `SENSOR_API_ENCRYPTION_KEY` | Relire les clés de capteurs déjà enregistrées : la même que sur l'ordinateur |
| `OPENROUTER_API_KEY`, `OPENROUTER_MODEL` | L'assistant |
| `JWT_SECRET` | Signer les connexions. Nouvelle valeur à chaque copie : la changer déconnecte tout le monde |
| `READ_ONLY_ACCOUNTS` | Les comptes que l'on peut visiter sans rien modifier |

**Capteurs VisioGreen.** `PDG_API_KEY` n'est pas copiée : avec elle, chaque visiteur verrait les
mesures de la ferme partenaire. Sans elle, la page Capteurs indique que les mesures ne sont pas
disponibles. Pour l'ajouter, il faut une clé neuve et l'accord de VisioGreen.

## 4. Régler le service

Dans l'onglet **Settings** du service :

1. **Region** : la Virginie (`us-east4`), à côté de la base Neon. Chaque clic est ainsi plus rapide.
2. **Healthcheck Path** : `/health`.
3. **Wait for CI** : activé. Railway attend alors que les contrôles GitHub soient bons.

Cliquez sur **Deploy** pour appliquer les changements. La première construction est la plus longue,
car elle installe Flutter.

## 5. Obtenir l'adresse

1. Quand le déploiement est vert, ouvrez **Settings**, **Networking**, puis **Generate Domain**.
2. Ouvrez l'adresse obtenue, sur l'ordinateur et sur le téléphone.

À vérifier avant de la partager :

- la page d'accueil et la carte s'affichent ;
- la connexion au compte de démonstration marche ;
- l'accueil montre les parcelles et la météo ;
- l'assistant répond à une question ;
- « Reporter ou retirer » un travail affiche « Compte de démonstration : rien n'est enregistré ici ».

## 6. Juste avant de publier sur LinkedIn

Les dates de la ferme de démonstration sont calées sur le jour de sa création. Pour qu'elle soit à
jour, avec le serveur lancé sur votre ordinateur :

```powershell
node backend/scripts/create-demo-account.js --refaire
```

Cette commande supprime le compte `utilisateur.demo@gmail.com`, et lui seul, puis le recrée. Son mot
de passe est celui de `DEMO_PASSWORD` dans `backend/.env`. Vous pouvez donner l'adresse et ce mot de
passe dans la publication : en ligne, ce compte se visite mais ne se modifie pas.

## Ce qui protège l'application en ligne

| Risque | Protection |
|---|---|
| Essais de mots de passe | 10 erreurs par compte et par visiteur, puis 15 minutes d'attente |
| Comptes créés en masse | 30 par heure et par visiteur |
| Assistant épuisé par une personne | 15 questions par jour et par compte, 40 par visiteur |
| Compte de démonstration abîmé | Lecture seule ; les questions d'un visiteur ne sont pas montrées aux autres |
| Accès au réseau interne par une adresse de capteurs | Adresse refusée |

Ces compteurs repartent de zéro quand l'application redémarre.

## Ensuite

- **Mettre à jour** : chaque envoi sur la branche `main` de GitHub remet l'application en ligne.
- **Revenir en arrière** : onglet **Deployments**, puis l'ancienne version, **Rollback**. L'offre
  gratuite ne garde une ancienne version que 24 heures.
- **Une panne** : onglet **Deployments**, puis **View logs**. Les messages en rouge disent ce qui manque.
- **Tout arrêter** : supprimez le service dans Railway. La base Neon n'est pas touchée.
