# Configuration Supabase

1. Dans Supabase, ouvrez **SQL Editor**, collez `setup.sql` et exécutez-le. Réexécutez ce script après une mise à jour afin d’appliquer les changements de schéma.
2. Dans **Authentication → Users**, créez un compte e-mail/mot de passe pour chaque agent. L’application ne propose pas d’inscription publique.
3. Vérifiez que le fournisseur **Email** est activé et désactivez les inscriptions publiques dans les paramètres d’authentification.
4. Déployez `index.html`.

La table `public.quotes` et ses règles RLS limitent chaque agent à ses propres devis. Le navigateur utilise uniquement la clé publishable ; ne mettez jamais une clé `service_role` dans le site.

À la première visualisation, un nouveau devis est automatiquement enregistré comme brouillon et reçoit un numéro au format `DEV-AAAAMMJJ-0001`, visible immédiatement sur l’aperçu. Le compteur repart à `0001` chaque jour (heure de Brazzaville) et est attribué par la base de données pour éviter les doublons si plusieurs agents enregistrent en même temps. Les anciens numéros sont conservés.
