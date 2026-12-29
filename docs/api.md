# API `/api/v1`

Utilisée par l'app iOS. L'app web continue de passer par les Server Actions.

## Authentification

1. `POST /api/auth/sign-in/email` avec `{ "email", "password" }`.
2. Lire l'en-tête de réponse **`set-auth-token`** (le `token` du corps, non signé, est refusé).
3. Envoyer `Authorization: Bearer <jeton>` à chaque appel.

Les appels à `/api/auth/*` exigent un en-tête `Origin` égal à l'adresse du site.
`POST /api/auth/sign-out` révoque le jeton. Les cookies ne donnent pas accès à `/api/v1`.

## Conventions

- Succès : `{ "data": … }`, ou `204` sans corps. Erreur : `{ "error": "message affichable" }`.
- Codes : `400` donnée invalide, `401` non connecté, `404` introuvable ou pas à vous, `409` conflit.
- Dates : jours civils `AAAA-MM-JJ`, fuseau Europe/Paris. Montants : nombres positifs, le `type` donne le sens.
- `PUT` remplace l'objet entier.

## Routes

| Route | Méthodes | Notes |
|---|---|---|
| `/me` | GET, PUT | |
| `/accounts`, `/accounts/:id` | GET, POST, PUT, DELETE | Solde calculé. `409` si une récurrente utilise le compte |
| `/transactions` | GET, POST | Filtres : `from`, `to`, `accountId`, `type`, `categoryId`, `search`, `limit`, `cursor` |
| `/transactions/:id` | GET, PUT, DELETE | |
| `/pending`, `/pending/:id` | GET, POST, PUT, DELETE | Dépense ou revenu, sans date |
| `/pending/:id/validate` | POST | `{ "date" }` obligatoire, pas dans le futur. Renvoie l'opération créée |
| `/summary?from&to&accountId` | GET | Revenus, dépenses, virements, catégories, en attente |
| `/trend?months&accountId` | GET | Revenus et dépenses par mois |
| `/forecast` | GET | Solde de fin de mois, tous comptes |
| `/categories`, `/categories/:id` | GET, POST, PUT, DELETE | Modification et suppression : catégories personnelles seulement |
| `/categories/:id/toggle` | POST | Masque une catégorie système, pour tous les utilisateurs |
| `/recurring`, `/recurring/:id` | GET, POST, PUT, DELETE | |
| `/recurring/:id/toggle` | POST | |
| `/recurring/suggestions` | GET | Triées par probabilité, jamais ajoutées seules |

## Opérations en attente

Elles ont leur propre table (`PendingTransaction`) : elles ne peuvent entrer ni dans un
solde ni dans une statistique. Elles comptent seulement dans `/forecast`.
