# Stories, page d'accueil publique et tableaux de bord — design

Date : 2026-12-17. Demandé par Malick (créateur de Koolab, non-développeur).

## Intention

Koolab est en ligne (https://koolab.art) et se prépare au lancement auprès d'élèves en art et de jeunes créatifs.
Malick veut quatre choses :

1. **Page d'accueil publique, pro** : présenter Koolab aux nouveaux avant l'écran de connexion. On la retouchera ensemble ensuite.
2. **Stories façon Instagram, avec musique** : contenu éphémère (24 h) pour montrer le travail en cours.
3. **Son tableau de bord à lui** : suivre inscriptions, publications, signalements.
4. **Un tableau de bord pro pour chaque créatif** : suivre l'évolution de son compte, comme les statistiques Instagram.

Pourquoi : rendre l'appli crédible et vivante pour le lancement, et donner aux créatifs une raison de revenir (voir leurs stats grimper).

## Objectifs / non-objectifs / anti-objectifs

- Objectifs : les 4 morceaux ci-dessus, utilisables sur téléphone, dans le style noir/jaune actuel, en français (tutoiement).
- Non-objectifs : catalogue de musique sous licence (impossible sans payer les maisons de disques) ; historique des stats avant la mise en ligne ; notifications push ; nettoyage automatique côté serveur des vieilles vues.
- Anti-objectifs : alourdir le chargement de l'appli pour tout le monde (les vues ne doivent pas être téléchargées à chaque ouverture) ; exposer les données des membres aux visiteurs non connectés ; laisser un autre que Malick lire les signalements.

## Contraintes (projet existant)

- Un seul fichier `index.html`, sans build (règle de CLAUDE.md). Interface en français, mobile d'abord.
- Données : table `items` (`id, kind, owner, to_user, data jsonb, created_at`), une ligne par objet ; `KB.pull` charge tout (`select('*')…limit(10000)`) ; `KB.sync` envoie les diffs pour les `KINDS` listés.
- RLS : lecture de tout pour les connectés (sauf `messages`), écriture uniquement de ses propres lignes. Les visiteurs non connectés ne lisent rien.
- Storage `media` : public, 50 Mo max, types autorisés = images et vidéos (pas d'audio aujourd'hui).
- `reports` : insertion seulement, personne ne peut lire via l'appli.
- Abonnements : `profile.data.follows` (liste de nums), sans date.

## Approches (choix des statistiques créatifs)

- **A. Stats sans vues** : à partir des données existantes (étincelles, commentaires, reposts, notes, abonnés). Rapide, aucune donnée nouvelle, mais pauvre comparé à Instagram.
- **B. Stats avec vues** — **choisie par Malick** : on commence à enregistrer les vues (profil, projet, story) et la date des nouveaux abonnements. Courbes 7/30 jours, comptes touchés, comme Instagram. Démarre à zéro le jour de la mise en ligne.

Choix de construction (décidés par Claude, annoncés à Malick) : tout dans `index.html` ; la page d'accueil remplace l'écran de connexion pour les visiteurs non connectés ; le tableau de bord admin est caché et réservé au compte de Malick ; stories et vues rangées dans `items` sans changer la structure ; deux petits ajouts SQL (audio dans Storage, lecture des signalements pour l'admin).

## Design

### 1. Page d'accueil publique
- Affichée quand il n'y a pas de session, à la place du formulaire de connexion (`authForm`). Liens directs `#connexion` / `#inscription` possibles ; un retour de lien email (confirmation, `type=recovery`) continue d'aller au bon formulaire.
- Contenu (première version, à retoucher avec Malick) : logo + « Les créatifs font mieux ensemble. » ; une phrase d'accroche pour élèves en art et jeunes créatifs ; 3 blocs (Montre ton travail · Trouve tes collaborateurs · Monte des projets à plusieurs) ; une bande d'affiches génératives (`art()`) en guise d'exemples — **pas de vrais projets**, car les visiteurs non connectés ne peuvent pas les lire ; boutons « Créer mon compte » (→ formulaire inscription) et « J'ai déjà un compte » (→ connexion) en haut et en bas ; pied de page : confidentialité, conditions, contact@koolab.art.
- Défilement vertical plein écran, même cadre iPhone sur grand écran.
- **Animations (demandées par Malick)** : entrée du logo et du slogan (apparition + léger rebond des lunettes), mots de l'accroche qui arrivent un par un, blocs qui glissent en apparaissant au défilement, bande d'affiches qui défile en continu, bouton principal qui « respire » doucement. CSS + IntersectionObserver, légères ; désactivées si le téléphone demande moins d'animations (`prefers-reduced-motion`).

### 2. Stories avec musique
- Données : `items.kind='stories'`, `data = {id, authorId, media, music?: {url, name, start}, createdAt, expiresAt}` (expiresAt = +24 h). Ajouté à `KINDS`.
- Fil : rangée de ronds en haut de l'Accueil. Mon rond en premier avec un « + ». Anneau jaune = story non vue (vu gardé par appareil, `kb-sseen-<num>`), gris = vue. Seulement les stories non expirées, des profils non bloqués.
- Lecteur plein écran : barres de progression en haut, photo 5 s / vidéo jusqu'à 15 s, toucher à droite = suivante, à gauche = précédente, glisser vers le bas = fermer, appui long = pause. Passe automatiquement à l'auteur suivant. Nom du son affiché en bas avec une petite icône ♪. Bouton son coupé/activé (les navigateurs bloquent le son automatique sans geste ; le premier toucher l'active).
- Créer : bouton « + » → choisir photo ou vidéo (réutilise `upImage` / `storeVideo`) → écran d'aperçu → « Ajouter un son » (fichier audio du téléphone : mp3/m4a/aac/wav, 5 Mo max ; envoyé dans `media` sous `<uid>/a<id>.<ext>`) avec un curseur pour choisir le moment de départ ; nom du son modifiable (par défaut le nom du fichier) → « Partager ». Rappel discret : « Utilise un son dont tu as les droits. »
- Mes stories : dans le lecteur, « Vu par N » ouvre la liste des personnes ; bouton supprimer. Les stories expirées de l'utilisateur sont supprimées par son appli au démarrage (fichiers Storage compris).

### 3. Vues (base des stats)
- `items.kind='views'`, `owner` = qui regarde, `to_user` = uid du propriétaire du contenu, `data = {t:'p'|'pf'|'pr'|'s', target, day:'AAAA-MM-JJ'}` (p = profil, pf = portfolio/projet réalisé, pr = projet, s = story).
- Une seule ligne par (spectateur, cible, jour) — dédoublonnée sur l'appareil ; on n'enregistre pas ses propres vues ni celles des profils de démo.
- **Jamais téléchargées par `KB.pull`** (filtre `kind <> 'views'`) ; pas dans `KINDS`. Écriture directe par insertion. Lecture à la demande seulement : stats (`to_user = moi`) et « Vu par » d'une story.
- Abonnements datés : à partir de maintenant, s'abonner écrit aussi `profile.data.followedAt[num] = date` (supprimé au désabonnement).

### 4. Tableau de bord pro (chaque créatif)
- Bouton « Tableau de bord » sur mon profil, à côté de « Modifier le profil ». Écran plein, période 7 j / 30 j.
- Cartes chiffres avec évolution vs période précédente : comptes touchés (spectateurs uniques), vues du profil, vues des projets, abonnés gagnés, interactions (étincelles + commentaires + reposts + notes reçus, datés par `created_at`).
- Graphique en barres des vues par jour. Top 3 projets (vues + interactions). Stories de la période avec leurs vues.
- Petit texte : « Les vues sont comptées depuis le 17 décembre 2026. »

### 5. Tableau de bord admin (Malick)
- Accès : seulement si `KB.user.id` = uid de Malick (constante `ADMIN`). Entrée : ligne « Tableau de bord Koolab » dans Modifier le profil > section Studio/Sécurité, et `#admin`.
- Contenu : inscrits (total, 7 j, 30 j, courbe par jour depuis `profiles.created_at`) ; publications (projets, posts, stories, commentaires) sur 7/30 j ; membres actifs (ayant publié ou interagi) ; signalements à traiter (liste : qui, quoi, raison, date ; liens vers le contenu ; bouton « Traité »).
- SQL : règle de lecture (et mise à jour du champ « traité ») de `reports` réservée à l'uid de Malick ; ajout de la colonne `done boolean default false` si absente.

### 6. SQL à coller une fois (par Malick ou Claude dans Supabase)
- `storage.buckets` `media` : ajouter `audio/mpeg, audio/mp4, audio/aac, audio/x-m4a, audio/wav` aux types autorisés.
- `reports` : `alter table … add column if not exists done boolean default false` ; policies select/update pour l'uid admin.
- Index `items(to_user, kind)` pour lire vite les vues.
- Le tout ajouté (idempotent) à `supabase/schema.sql` et `supabase/storage.sql`.

## Laissé au constructeur
- Mise en page exacte, animations, textes secondaires (dans le style existant).
- Comment brancher la page d'accueil dans `KB.start` sans casser le démarrage instantané (`kb-me`) ni les liens email.
- Format de stockage local du « vu » des stories.

## Ordre de livraison
1. SQL (audio, reports, index) — 2. Page d'accueil — 3. Vues + abonnements datés — 4. Stories + musique — 5. Tableau de bord pro — 6. Tableau de bord admin. Mise en ligne après chaque étape testée en local.
