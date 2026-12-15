# Koolab

Réseau social mobile pour créatifs freelance. Une page web (`index.html`) + une base Supabase.

## Tester en local (sur téléphone)

```powershell
powershell -ExecutionPolicy Bypass -File serve.ps1
```

Puis, sur le téléphone connecté au même Wi‑Fi, ouvrir l'adresse affichée (`http://<IP du PC>:8080/`).
Si ça ne charge pas : autoriser PowerShell dans le pare-feu Windows (réseau privé).

## Base de données (Supabase)

1. Supabase > SQL Editor > New query : coller `supabase/schema.sql`, puis **Run**.
2. Supabase > Authentication > URL Configuration : ajouter chaque adresse où l'appli tourne
   (ex. `http://192.168.0.188:8080`, puis le domaine final) dans **Site URL** et **Redirect URLs**.

## En ligne

Le site est publié par GitHub Pages : https://malickmbodje.github.io/koolab/
Chaque envoi (`git push`) sur `main` met le site à jour en 1 à 2 minutes.

Reste à faire : relier le domaine Namecheap (DNS) et l'ajouter dans Supabase (étape 2 ci-dessus).

Le contexte complet du projet est dans [CLAUDE.md](CLAUDE.md).
