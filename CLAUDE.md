# Koolab — contexte du projet

Koolab est un réseau social mobile pour créatifs freelance (graphistes, rappeurs, vidéastes…).
Slogan : « Les créatifs font mieux ensemble. » Look noir et jaune (`#ffd23f`), logo à lunettes,
affiches génératives colorées, typo Unbounded + Inter Tight. Interface en français.

Le projet a été construit dans une conversation claude.ai, puis repris ici (Claude Code) le 2026-12-15.
L'appli fonctionne : comptes, données partagées en ligne via Supabase.

## Fichiers

| Fichier | Rôle |
|---|---|
| `index.html` | **L'appli entière** (HTML + CSS + JS dans un seul fichier, ~835 lignes, sans build). |
| `supabase/schema.sql` | Schéma de la base : tables `profiles` et `items`, sécurité RLS. À exécuter dans Supabase > SQL Editor. |
| `serve.ps1` | Petit serveur local pour tester sur téléphone (même Wi‑Fi). `powershell -ExecutionPolicy Bypass -File serve.ps1` puis `http://<IP du PC>:8080/`. |
| `archive/index-v1-sans-supabase.html` | Ancienne version, données uniquement en local (localStorage). Référence seulement. |
| `prive/` | Documents personnels (commande Namecheap). **Ignoré par Git**, ne jamais publier. |

## Fonctionnalités

Cinq onglets façon Instagram : Accueil, Découvrir, Messages, Recherche, Profil (navigation par `location.hash`, ex. `#decouvrir`).
- Fil de projets, swipe de projets (droite = intéressé, gauche = passer).
- Découvrir façon Reels : projets réalisés en plein écran, slider d'images, notation.
- Appels à collaboration par rôle : postuler, accepter des candidatures, invitations.
- Profils avec portfolio, abonnements, badges gagnés par les collaborations.
- « Étincelles » (likes), reposts, notes, commentaires, messages privés.
- Écran d'ouverture animé (splash) ; sur grand écran (dès 900 px), menu à gauche et contenu large (plus de cadre d'iPhone).

## Architecture du code (`index.html`)

- Données de démo dans un `<script id="seed" type="application/json">` → `SEED`.
- État global `S` (sauvegardé dans `localStorage` sous la clé `rcf-v2`), `save()` puis `render()`.
- `ME` = numéro (`num`) du profil connecté. Actions utilisateur dans l'objet `A` (`data-act="..."`).
- Partie en ligne : objet `KB` en fin de fichier (« Koolab en ligne »).
  - `KB.start()` crée le client Supabase, gère la session et l'écran de connexion (`authForm`).
  - `KB.enter()` crée le profil au premier login. Le **premier compte** récupère le profil n°1 (Malick, le créateur) et ses projets locaux.
  - `KB.pull()` charge `profiles` + `items` et les fusionne avec une base de démo réduite (`DEMO_KEEP=[9,12]`, profils de démo gardés).
  - `KB.sync()` / `KB.flush()` : envoi différé (400 ms) des changements, par diff avec des instantanés JSON (`KB.snap`).
  - `KB.refresh()` : recharge toutes les 20 s (sauf si une fenêtre est ouverte ou qu'on écrit).
- Identifiants : `nid()` génère des grands nombres basés sur `Date.now()` pour éviter les collisions entre appareils.

## Performance (2026-12-15)

- supabase-js épinglé en version exacte (`@2.120.1/dist/umd/supabase.js`, cache immuable) et chargé en `defer` :
  `KB.start` est lancé au `DOMContentLoaded` si `window.supabase` n'est pas encore là.
- Démarrage instantané : `kb-me` (localStorage) garde `{u: uid, n: num}` ; si le jeton Supabase local correspond,
  l'appli s'affiche aussitôt avec les données en cache (`KB_CACHE`), puis `KB.enter(true)` rafraîchit en silence.
  `KB.ready` bloque l'envoi (`KB.sync`) tant que la première synchro n'est pas faite.
- **Médias dans Supabase Storage** (bucket public `media`, `supabase/storage.sql`) :
  photos `<uid>/i<id>.jpg` (1440 px, JPEG 0,8), vidéos `<uid>/v<id>_<l>x<h>` + affiche `….jpg` (50 Mo max).
  Les objets de l'appli gardent l'URL publique (photos) ou `vid:<chemin>` (vidéos ; `vmeta()` déduit affiche et format du chemin).
  Envoi sans `upsert` : `upsert:true` exige une règle SELECT sur `storage.objects` (absente) et faisait échouer tous les envois.
  `KB.migrate()` (après la 1re synchro) déplace les anciennes photos base64 et vidéos IndexedDB de l'utilisateur connecté.
  Anciennes clés vidéo sans `/` = vidéos restées sur un seul appareil (lues depuis IndexedDB).

## Connexion (2026-12-15)

- « Se souvenir de moi » (coché par défaut) : email gardé dans `kb-email` et pré-rempli ; enregistrement du mot de passe proposé
  (`PasswordCredential` sur Chrome/Android, Safari le fait seul). Décoché : `kb-temp` → le jeton Supabase est effacé au prochain
  lancement si `sessionStorage.kb-live` n'existe plus (navigateur fermé).
- Lien « mot de passe oublié » : `KB.start` repère `type=recovery` dans l'adresse avant `getSession()` et affiche le formulaire
  « nouveau mot de passe » (sinon le lien ouvrait directement le compte).

## Supabase

- Projet : `https://iurboqslwzxuprtevltd.supabase.co`
- Clé utilisée dans le code : clé **publishable** (`sb_publishable_…`). Elle est faite pour être publique ;
  la sécurité repose sur les règles RLS de `schema.sql`. **Ne jamais mettre la clé `service_role` / secret dans le code.**
- Tables :
  - `profiles (id uuid = auth.users.id, num bigint unique, data jsonb)` — `num` est l'id du profil dans l'appli.
  - `items (id bigint, kind text, owner uuid, to_user uuid, data jsonb)` — un objet de l'appli par ligne.
    `kind` ∈ `projects, portfolioItems, comments, messages, applications, sparks, reposts, ratings, pfSparks, pfRatings, posts`.
- RLS : tout utilisateur connecté lit tout, sauf les `messages` (expéditeur/destinataire seulement) ;
  on ne crée/supprime que ce qui est à soi ; le destinataire peut modifier (ex. accepter une candidature).
- Auth : email + mot de passe, confirmation par email, mot de passe oublié. Les liens de redirection utilisent
  `location.origin + location.pathname` → **l'adresse du site doit être ajoutée dans Supabase > Authentication > URL Configuration**
  (Site URL + Redirect URLs) à chaque nouvelle adresse (localhost, domaine final…).
- Images : stockées en data-URL dans le JSON (`data`). Limite pratique : les grosses images peuvent être refusées (toast « Image trop lourde »).
  Piste d'amélioration : Supabase Storage.

## Confiance et sécurité (2026-12-15)

- `legal.html` : politique de confidentialité (#confidentialite) et conditions (#conditions), 14 ans minimum, contact `contact@koolab.art`.
- Dans `index.html` (bloc « Confiance et sécurité ») : `A.report` → table `reports` ; `A.block`/`A.unblock` → `P(ME).blocked`
  (le `render` enveloppé masque tout ce qui vient des profils bloqués, sans modifier les données) ;
  `A.delacct` efface les fichiers Storage de l'utilisateur puis appelle `rpc('delete_my_account')`.
- SQL correspondant dans `schema.sql` (sections 4 et 5) et `storage.sql` (règle « lister mes fichiers »).
- Icônes et aperçu de partage dans `img/` (générés), `manifest.webmanifest`.
- `.github/workflows/supabase-reveil.yml` : ping de la base tous les 3 jours (GitHub Actions), en ligne et testé le 2026-12-15.
  Réponse attendue 401 (« permission denied », Postgres atteint = activité) ; le jeton gh a maintenant le droit `workflow`.
- SQL des sections 4–5 de `schema.sql` et la règle « lister mes fichiers » de `storage.sql` : lancés dans Supabase le 2026-12-15.
- Stratégie de lancement : doc Claude https://claude.ai/artifact/SLvnXuLH37xv79giV9b8a4

## Emails (fonctionnels depuis le 2026-12-15)

- Envoi via **Resend** (SMTP), expéditeur `Koolab <no-reply@koolab.art>`, domaine koolab.art vérifié (DNS chez Namecheap : `resend._domainkey`, `rsend`, `send`, `_dmarc`).
- Supabase > Authentication > SMTP rempli par l'**intégration Resend ↔ Supabase** (Resend > Settings > Integrations), clé « Supabase Integration ».
  Panne passée : « 535 Invalid username » quand le SMTP était rempli à la main. Diagnostic : Supabase > Logs > Auth (ligne ERROR).
- « Confirm email » activé. Limite d'envoi : 100 emails/h (Authentication > Rate Limits ; l'intégration l'avait baissée à 25).
- `contact@koolab.art` : redirection Namecheap (Domain > Redirect Email) vers le Gmail de Malick (MX eforward*.registrar-servers.com).
  Pour répondre en tant que contact@ : Gmail > « Envoyer en tant que » via smtp.resend.com (clé Resend à part).
- Modèles en français dans `supabase/emails/` (confirmation, mot de passe), collés dans Supabase > Emails > Templates.
  Fond clair + logo en image : le jaune sur fond noir devenait marron/vert dans Gmail en mode sombre.

## GitHub et mise en ligne

- Dépôt : https://github.com/MalickMbodje/koolab (public), branche `main`.
- En ligne via **GitHub Pages** sur **https://koolab.art** (HTTPS forcé, certificat auto ; www et malickmbodje.github.io/koolab redirigent).
  Chaque `git push` sur `main` met le site à jour (1–2 min). Le fichier `CNAME` doit rester à la racine.
- DNS chez Namecheap (BasicDNS) : 4 A Records `@` → 185.199.108–111.153, CNAME `www` → malickmbodje.github.io.
- `reseau-creatifs-freelance (1).json` : export de données de l'appli envoyé à la main sur GitHub ; pas utilisé par le code.
- Supabase > Authentication > URL Configuration doit contenir `https://koolab.art` (Site URL + Redirect URLs).

## Règles de travail

- Garder un seul fichier `index.html` sans outil de build, sauf décision contraire de Malick.
- Interface et textes en français, tutoiement.
- Tester sur téléphone (mobile d'abord) après chaque changement d'interface.
- Tout changement de schéma : modifier `supabase/schema.sql` (idempotent : `if not exists`, `drop policy if exists`) et le relancer dans Supabase.

## Notifications, connexion et sécurité (2026-12-16)

- Profils de démo retirés (`DEMO_KEEP=[]`) ; `KB.pull` ignore à l'affichage ce qui pointe vers un profil ou projet disparu, sans rien effacer de la base.
- Cloche 🔔 (`notifs()`, `A.notifs`) : calculée à partir des données (étincelles, commentaires, reposts, notes, candidatures, invitations, messages, mentions `@pseudo`, nouveaux abonnés).
  « Vu » gardé par appareil dans `kb-nseen-<num>` ; abonnés vus dans `kb-fol-<num>` (pas de date dans les données). Pas encore de notifications push sur le téléphone.
- Boutons « Continuer avec Google » / « avec mon numéro » : n'apparaissent que si le fournisseur est activé dans Supabase (lu via `/auth/v1/settings`).
  Google : **actif depuis le 2026-12-17** (projet Google Cloud `koolab`, client OAuth web « Koolab », origine https://koolab.art, redirection `…supabase.co/auth/v1/callback` ; app « En production », pages légales dans Branding ; secret collé par Malick dans Supabase). SMS : demande un compte Twilio (payant).
- Double vérification (TOTP, appli d'authentification) : Modifier le profil > Sécurité (`A.mfa`) ; à la connexion `KB.mfaGate()` demande le code.

## Page d'accueil, stories, statistiques, admin (2026-12-17)

- Design : `docs/superpowers/specs/2026-12-17-stories-accueil-tableaux-design.md` ; plan : `docs/superpowers/plans/2026-12-17-stories-accueil-tableaux.md`.
- **Page d'accueil publique** (`landing()`, `LAND_CSS`) : affichée par `KB.start` quand il n'y a pas de session ; `#connexion` / `#inscription` ouvrent directement le formulaire ;
  `authShell` est enveloppé (retire `#land`), `authForm` ajoute « ‹ Retour ». Animations CSS + IntersectionObserver, coupées par `prefers-reduced-motion`. À retoucher avec Malick.
- **Stories** : `items.kind='stories'` (dans `KINDS`), `{id, authorId, media, music?:{url,name,start}, createdAt, expiresAt(+24 h)}`. Rangée `storyRail()` en tête du fil
  (remplace l'ancienne rangée de raccourcis profils), lecteur `#sv` (`svOpen/svShow/svNext`), création `A.storyNew`, son `upAudio` (`<uid>/a<id>.<ext>`, 5 Mo).
  « Vu » par appareil `kb-sseen-<num>`. `sClean()` supprime ses stories expirées (et fichiers) une fois par session.
- **Vues** : `items.kind='views'`, `owner`=spectateur, `to_user`=propriétaire, `data {t:'p'|'pf'|'pr'|'s', target, day}` ; une par cible/jour/appareil (`kb-views-<num>`).
  Jamais chargées par `KB.pull` (`.neq('kind','views')`) ; lues par `KB.views(sinceDay)`. RLS : lisibles seulement par owner/to_user (comme les messages).
  Abonnements datés : `profile.followedAt[num]` (depuis le 2026-12-17).
- **Tableau de bord pro** : bouton « 📊 Stats » sur son profil → `A.stats(7|30)` / `statsData(days)`.
- **Admin** : `ADMIN` = uid de Malick ; `A.admin` (depuis Stats › « Koolab (admin) » ou `#admin`) : inscriptions, publications, membres actifs, signalements (`reports.done`, `A.rdone`).
- SQL lancé le 2026-12-17 : audio dans le bucket `media`, `reports.done` + règles admin, index `items(to_user, kind)`, règle « contenus lisibles » avec `views`.

## Refonte visuelle (2026-12-21, branche `refonte-unslop`)

- Direction : atelier de sérigraphie et mur d'affiches. Les affiches portent la couleur, l'interface reste neutre.
- Signature « la place libre » : `seat()` / `crew()` montrent l'équipe comme un générique ; un rôle ouvert = rond vide en pointillés.
- Couleurs en variables CSS (`--bg --sf --sf2 --ink --mut --ln --su --on`), clair et sombre via `light-dark()`. Jaune `--su` réservé à l'action principale et à la donnée importante.
- Titres Unbounded 500, texte Inter Tight 400 à 600 ; seul le logo reste en 800. Espacements par pas de 4 px. Pas d'effet verre, de halo ni d'emoji dans l'interface.
- Icônes : un seul jeu au trait, `U` / `ic()`.
- Rayons : affiches 4, boutons 8 à 10, cartes 12, fenêtres 16. Une seule courbe d'animation : `--e`.
- Mobile : cinq onglets en bas. Dès 900 px : barre latérale de 240 px (Notifications et Publier en bas).
- Accueil public : `landing()` et `wall()` (mur d'affiches, aussi utilisé sur la page de connexion).

## Réglages « vraie appli » sur téléphone (2026-12-21)

- Tout nouveau `:hover` va dans `@media (hover:hover) and (pointer:fine)` ; le retour au toucher passe par `:active`.
- `backSync(clé, ouvert, fermer)` : le bouton retour d'Android ferme la fenêtre du dessus (`CloseWatcher`, Chrome Android). À appeler pour toute nouvelle fenêtre plein écran.
- Encoche : `.top` et `.vbar` ajoutent `env(safe-area-inset-top)`. Barre d'état iPhone en `default` (lisible en clair) ; `barTint()` change la couleur de la barre sur l'accueil public.
- La barre d'onglets se cache pendant la saisie sur écran tactile. Champs en 16 px minimum (sinon l'iPhone zoome).
- À vérifier sur de vrais téléphones : l'émulation d'ordinateur ne montre pas ces réglages fidèlement.

## Animations et accueil public (2026-12-21)

- `.sheet` et `.viewer` s'ouvrent et se ferment par transitions CSS (320 ms à l'entrée, 200 ms à la sortie) avec `visibility`, pas `display` : pour savoir si une fenêtre est ouverte, tester la classe `on`.
- Swipe : carte lancée à plus de 110 px, ou plus tôt si le geste est rapide (0,4 px/ms).
- Écran d'ouverture : une fois par jour (`kb-splash`). Il reste dans la page jusqu'à la fin du script, car `WM` (le logo) en est copié.
- « Réduire les animations » garde les fondus et coupe les mouvements.
- Accueil : `demoVue(f)` rend de vrais composants avec les données de démo, jamais celles de l'appareil. `affiche()` donne une composition par métier (mur d'affiches seulement) ; les couvertures de l'appli restent sur `art()`.
- Étincelle (like) : `sparkFx()` (bouton) et `stamp()` (tampon du double-tape), en Web Animations, à lancer après le rendu. Rien au retrait ; simple fondu si les animations sont réduites.
- Symbole de l'étincelle : `SPARK` (SVG), rendu par `sym()`. Ne jamais écrire le caractère ✳ dans l'interface : il devient un emoji à carré vert sur téléphone.

## Navigation, synchro et corrections (2026-12-21)

- Fenêtres : `open(html)` / `close()` (feuille), `board()` / `vhide()` (plein écran). Fermeture par la personne = `quit()` : confirmation si un formulaire est commencé.
  Avant d'ouvrir un projet, un profil ou une conversation depuis une action : `leave(clé)`, qui remplit `TR` ; `A.vback` remonte d'un pas, la croix ferme tout.
- Bouton retour : `CloseWatcher` sur Android Chrome ; ailleurs (iPhone, ordinateur), entrée d'historique `{ov:1}` posée par `backSync` et lue dans `popstate`.
- `inertSync()` bloque ce qui est derrière une fenêtre ; le focus entre dans la fenêtre puis revient au bouton d'origine.
- `CURT` = onglet affiché, `YS` = position de défilement par onglet, `PARENT` = onglet allumé pour les pages sans onglet. Toucher l'onglet actif remonte en haut.
- Listes filtrées pendant la frappe : `live(champ, clé)` ne remplace que `#res`, jamais le champ.
- Messages non lus : `kb-read-<num>` (par appareil), pastille sur l'onglet Messages (non lus + demandes en attente). Conversation ouverte : `KB.chat()` toutes les 5 s.
- `mask(fn)` cache les profils bloqués pendant un rendu. Ne jamais appeler `save()` pendant un rendu : les données y sont filtrées.
- Lecture : `KB.all()` page par page (Supabase plafonne à 1000 lignes). `clean()` / `cleanP()` vérifient chaque ligne reçue (types, auteur = propriétaire de la ligne) : tout nouveau `kind` doit y passer, et dans `ownOf`.
- `S._sn` = empreinte de ce qui est en ligne. Au démarrage, `KB.unsent()` retrouve les changements faits hors ligne et `KB.pull` les renvoie.
- Ne jamais remplacer `S` par `fresh()` quand on est connecté : la synchro supprimerait les contenus en ligne. « Réinitialiser » ne touche qu'aux réglages.
- Liens venant des profils : toujours par `url()` (http et https seulement).

- Badge « Certifié Koolab » (rond rose, coche bleue au pinceau qui dépasse, réservé au compte de Malick) : `cert(p)`, donné par la liste `CERT` dans `index.html`. Jamais lu dans le profil, que chacun peut modifier.
- « Modifier le profil » (`A.editp`) : plein écran sur téléphone, lignes libellé + valeur (`.meR` dans `.meG`), aperçu immédiat de la photo et de la bannière. Sur téléphone, l'en-tête de mon profil affiche @pseudo + badge (`#appName`) et la page affiche le nom ; `.o-m` / `.o-d` = visible sur téléphone / ordinateur seulement.

## Appareil photo des stories (2026-12-21)

- `A.storyNew` ouvre `#cam` (état `CAM`) : photo ou vidéo de 15 s max, galerie, changement de caméra. Puis `storyEdit(fichier)` : son et partage.
- Filtres : `CFILT` (noms) et `CFS` (shader WebGL, `F` = numéro du filtre). Depuis le 2026-12-22 : retouches photo (Éclat, Doré, Argentique, Grain, Flash, Cinéma, Rêve, Noir), textures (Granit, Papier, Froissé, Affiche) et affiches Koolab (Sérigraphie, Trame). Les textures ne dépendent pas de `t`, sinon elles scintillent en vidéo. Vérifier tout nouveau filtre sur des peaux claires et foncées. Ne pas utiliser `ctx.filter` : absent de Safari. Les vidéos venant de la galerie n'ont pas de filtre.
- Vidéo : `MediaRecorder` sur `canvas.captureStream`, MP4 si possible, sinon WebM. Type envoyé sans `;codecs=` (liste de types du bucket).
- Caméra et micro coupés dès qu'on quitte `#cam` ou que l'appli passe en arrière-plan. Accès refusé ou absent : boutons `capture` du téléphone.
- Une story abandonnée avant « Partager » efface ses fichiers (`sFiles`).
- Texte d'une story : `story.txt = {t,x,y,z,c,k}` (position en proportion de l'image, taille en % de sa largeur, `TXC` couleurs, `TXK` styles). Il n'est pas gravé dans l'image : `ctxt()` le vérifie, `txHtml()` l'affiche, `txFit()` cale le calque sur l'image.

## Accueil public (2026-12-23)

- Principes repris du skill Astryx, sans React ni build : couleurs de l'accueil en variables `--l-*` (en tête de `LAND_CSS`), barre permanente `.bar` dès 900 px (sur téléphone : `.dock`), questions fréquentes en `<details>` (réponses tirées de `legal.html` : les garder d'accord).
- Aperçu à onglets : `VUES` rend les vrais écrans par `demoVue()`, sans leurs `id`. Un nouvel onglet = une entrée dans `VUES` et dans `tabs`. Sur l'accueil, pas de liens `#…` : `location.hash` sert à la navigation de l'appli (utiliser `data-go`).

## Mesure des visites (2026-12-25)

- GoatCounter, compte `koolab` (tableau de bord : https://koolab.goatcounter.com), sans cookie. Petit script en fin de `<head>` dans `index.html` et `legal.html`.
- Ne pas le remplacer par leur `count.js` : il transmet toute l'adresse, y compris les codes de connexion (`?code=`). Ici, seuls `ref` et `utm_*` partent.
- Une visite par chargement de page, sur koolab.art seulement (rien en local). Décrit dans `legal.html`.
