# Motion Finance pour iPhone

SwiftUI, iOS 18 ou plus. Ouvrir `MotionFinance.xcodeproj`, choisir un simulateur, puis lancer (⌘R).

L'app parle à l'API décrite dans [`docs/api.md`](../docs/api.md). Le serveur local doit tourner (`pnpm dev`).
Son adresse est le réglage `API_BASE_URL` du projet, `http://localhost:3000` par défaut.
Elle doit être identique à `BETTER_AUTH_URL` côté serveur, sinon la connexion est refusée.

- `App` : démarrage et parcours d'ouverture
- `Core` : données, dates, montants, accès à l'API
- `Security` : Trousseau, code, Face ID
- `Design` : couleurs, bouton principal, icônes
- `Features` : écrans
