-- Koolab : base de données en ligne
-- À coller dans Supabase > SQL Editor > New query, puis cliquer sur "Run".

-- 1. Profils : un par compte
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  num bigint unique not null,          -- numéro du profil dans l'app
  data jsonb not null default '{}',    -- nom, métier, ville, bio, abonnements...
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- 2. Contenus : projets, portfolio, commentaires, messages, étincelles, notes...
create table if not exists public.items (
  id bigint primary key,
  kind text not null,                  -- projects, portfolioItems, comments, messages...
  owner uuid not null default auth.uid() references auth.users(id) on delete cascade,
  to_user uuid references auth.users(id) on delete cascade,  -- destinataire (message, candidature)
  data jsonb not null,
  created_at timestamptz default now()
);
create index if not exists items_kind_idx on public.items(kind);

-- 3. Sécurité : chacun lit le réseau, mais ne modifie que ce qui est à lui
alter table public.profiles enable row level security;
alter table public.items enable row level security;

drop policy if exists "profils lisibles" on public.profiles;
drop policy if exists "créer mon profil" on public.profiles;
drop policy if exists "modifier mon profil" on public.profiles;
create policy "profils lisibles" on public.profiles for select to authenticated using (true);
create policy "créer mon profil" on public.profiles for insert to authenticated with check (id = auth.uid());
create policy "modifier mon profil" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "contenus lisibles" on public.items;
drop policy if exists "créer mes contenus" on public.items;
drop policy if exists "modifier mes contenus" on public.items;
drop policy if exists "supprimer mes contenus" on public.items;
-- Les messages privés ne sont lisibles que par l'expéditeur et le destinataire
create policy "contenus lisibles" on public.items for select to authenticated
  using (kind <> 'messages' or owner = auth.uid() or to_user = auth.uid());
create policy "créer mes contenus" on public.items for insert to authenticated with check (owner = auth.uid());
-- Le destinataire peut aussi mettre à jour (ex. accepter une candidature)
create policy "modifier mes contenus" on public.items for update to authenticated
  using (owner = auth.uid() or to_user = auth.uid());
create policy "supprimer mes contenus" on public.items for delete to authenticated using (owner = auth.uid());
