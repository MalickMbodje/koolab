# Stories, page d'accueil et tableaux de bord — plan

> Exécution : en natif dans cette session (superpowers:executing-plans), tâche par tâche.

**Goal:** Ajouter à Koolab une page d'accueil publique animée, des stories avec musique, l'enregistrement des vues, un tableau de bord pro par créatif et un tableau de bord admin.

**Architecture:** Tout dans `index.html` (pas de build). Nouvelles données dans `items` (`kind` = `stories`, `views`) ; les vues ne sont jamais chargées par `KB.pull`, seulement lues à la demande. Deux ajouts SQL idempotents.

**Tech Stack:** HTML/CSS/JS sans framework, supabase-js 2.120.1, Supabase (Postgres + RLS + Storage), GitHub Pages.

**Spec:** `docs/superpowers/specs/2026-12-17-stories-accueil-tableaux-design.md`

## Global Constraints
- Un seul fichier `index.html`, aucun outil de build, aucune nouvelle dépendance.
- Textes en français, tutoiement ; style noir `#151412` / jaune `#ffd23f`, typo Unbounded + Inter Tight.
- Jamais de clé secrète dans le code ; l'uid admin (public) seulement en constante `ADMIN`.
- SQL idempotent, recopié dans `supabase/schema.sql` / `supabase/storage.sql`.
- Animations désactivées avec `prefers-reduced-motion: reduce`.
- Tests : pas de framework ; vérification dans le navigateur intégré sur `serve.ps1` (localhost:8080), avec une copie jetable `zz-test.html` pour les tests de logique (supprimée ensuite). Mise en ligne (`git push`) après chaque tâche vérifiée.

## Review Focus
- Visiteur arrivant par un lien email (confirmation, `type=recovery`) → doit voir le bon formulaire, pas la page d'accueil.
- Utilisateur déjà connecté (démarrage instantané `kb-me`) → ne voit jamais la page d'accueil, même un instant.
- Story dont l'auteur est bloqué, supprimé ou expirée pendant la lecture → ignorée sans planter le lecteur.
- Fichier audio refusé (trop lourd, mauvais type, Storage sans audio) → message clair, la story peut partir sans son.
- `KB.pull` ne doit jamais télécharger les lignes `views` (sinon chargement de plus en plus lent).

---

### Task 1: SQL (audio, signalements admin, index des vues)
**Files:** Modify `supabase/storage.sql`, `supabase/schema.sql`.
- [ ] Ajouter `audio/mpeg, audio/mp4, audio/aac, audio/x-m4a, audio/wav` à `allowed_mime_types` du bucket `media`.
- [ ] `alter table public.reports add column if not exists done boolean default false;` + policies `reports admin lecture` (select) et `reports admin traité` (update) `using (auth.uid() = '<uid Malick>')`.
- [ ] `create index if not exists items_to_kind_idx on public.items(to_user, kind);`
- [ ] Lancer dans Supabase SQL Editor ; vérifier : envoi d'un petit mp3 accepté (ou requête `select allowed_mime_types from storage.buckets where id='media'`).
- [ ] Commit.

### Task 2: Page d'accueil publique animée
**Files:** Modify `index.html` (bloc avant `KB.start`, et fin de `KB.start`, `A.logout`).
**Interfaces:** Produces `landing()` (affiche `#land`), `LAND_CSS`. `landing()` est appelé à la place de `authForm()` quand il n'y a pas de session et pas de `type=recovery`/`#connexion`/`#inscription` ; boutons → `authMode='signup'|'login'; authForm()`. Un bouton « ← » dans `authForm` revient à `landing()`.
- [ ] Contenu selon le spec §1 (logo, accroche, 3 blocs, bande d'affiches `art()`, deux boutons en haut et en bas, pied de page légal + contact).
- [ ] Animations selon le spec §1 (CSS keyframes + IntersectionObserver `.rv` → `.in`).
- [ ] Vérifier dans le navigateur : session vide → page d'accueil ; « Créer mon compte » → formulaire inscription ; « ← » → retour ; `#connexion` → formulaire direct ; session existante (`kb-me`) → appli directe ; `prefers-reduced-motion` → aucun mouvement ; aucune erreur console.
- [ ] Commit + push, vérifier sur koolab.art.

### Task 3: Vues et abonnements datés
**Files:** Modify `index.html` (`KB.pull`, `A.follow`, ouverture profil/projet/portfolio).
**Interfaces:** Produces `view(t:'p'|'pf'|'pr'|'s', target:number, ownerNum:number)` — insère au plus une ligne par (cible, jour) par appareil (`kb-views-<num>` garde les clés du jour) ; ignore soi-même et les démos. Produces `KB.views(sinceDay:string): Promise<Array<{owner,data,created_at}>>` (lecture `to_user = moi`, `kind='views'`). `profile.data.followedAt[num]=ISO` écrit au follow, retiré à l'unfollow.
- [ ] `KB.pull` : ajouter `.neq('kind','views')`.
- [ ] Test (zz-test) : 2 appels `view('p',5,5)` le même jour → 1 seule insertion ; `view` sur `ME` → 0.
- [ ] Commit + push.

### Task 4: Stories avec musique
**Files:** Modify `index.html`.
**Interfaces:** `stories` ajouté à `KINDS`. Produces `storyRail()` (HTML de la rangée, en tête de `V.fil`), `A.story` (ouvre le lecteur pour un auteur), `A.storyNew` (création), `upAudio(file): Promise<string>` (URL publique, `<uid>/a<id>.<ext>`, 5 Mo max). Lecteur : `#sv` plein écran ; vu local `kb-sseen-<num>` ; `view('s', storyId, authorNum)` à chaque story vue ; « Vu par N » lit `KB.views` filtré sur la story. Au démarrage (après 1re synchro), suppression des stories expirées de l'utilisateur.
- [ ] Vérifier : créer story photo + son, story vidéo, lecture/avance/recul/fermeture, anneau jaune→gris, expiration simulée (expiresAt passé → absente), audio refusé → message et partage sans son, auteur bloqué → absent.
- [ ] Commit + push.

### Task 5: Tableau de bord pro
**Files:** Modify `index.html` (`profile()` boutons, nouvelle vue).
**Interfaces:** Produces `A.stats` (ouvre l'écran), `statsData(days:7|30)` → `{reach, profileViews, projectViews, newFollowers, interactions, byDay:number[], top:[{id,title,score}], stories:[{id,views}], prev:{…mêmes clés}}`.
- [ ] Test (zz-test) : avec fausses vues/interactions, `statsData(7)` renvoie les bons totaux et `prev` correct.
- [ ] Vérifier l'écran (7 j / 30 j, barres, top 3, mention « depuis le 17 décembre 2026 »).
- [ ] Commit + push.

### Task 6: Tableau de bord admin
**Files:** Modify `index.html`.
**Interfaces:** `const ADMIN='<uid Malick>'`. Produces `A.admin` / `#admin`, visible seulement si `KB.user.id==ADMIN`. Lit `profiles(created_at)`, `items` déjà en mémoire, `reports` (select), bouton « Traité » → update `done=true`.
- [ ] Vérifier : un autre compte ne voit ni l'entrée ni `#admin` ; chiffres cohérents ; « Traité » fonctionne.
- [ ] Mettre à jour `CLAUDE.md`, commit + push.
