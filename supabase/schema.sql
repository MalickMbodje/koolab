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
  using (kind not in ('messages','views') or owner = auth.uid() or to_user = auth.uid());
create policy "créer mes contenus" on public.items for insert to authenticated with check (owner = auth.uid());
-- Le destinataire peut répondre à une candidature ou une invitation, jamais modifier un message reçu
create policy "modifier mes contenus" on public.items for update to authenticated
  using (owner = auth.uid() or (kind = 'applications' and to_user = auth.uid()))
  with check (owner = auth.uid() or (kind = 'applications' and to_user = auth.uid()));
create policy "supprimer mes contenus" on public.items for delete to authenticated using (owner = auth.uid());

-- 4. Signalements : chacun peut signaler, personne ne lit depuis l'appli
--    (à consulter dans Supabase > Table Editor > reports)
create table if not exists public.reports (
  id bigint generated always as identity primary key,
  reporter uuid not null default auth.uid() references auth.users(id) on delete cascade,
  target text not null,                -- ex. 'profile:12' ou 'projects:1734…'
  reason text,
  created_at timestamptz default now()
);
alter table public.reports enable row level security;
drop policy if exists "signaler" on public.reports;
create policy "signaler" on public.reports for insert to authenticated with check (reporter = auth.uid());

-- 5. Supprimer son compte depuis l'appli (profil et contenus partent en cascade)
create or replace function public.delete_my_account() returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = auth.uid();
$$;
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- 6. Tableau de bord admin (2026-12-17) : seul le compte de Malick lit et traite les signalements
alter table public.reports add column if not exists done boolean default false;
drop policy if exists "reports admin lecture" on public.reports;
drop policy if exists "reports admin traité" on public.reports;
create policy "reports admin lecture" on public.reports for select to authenticated
  using (auth.uid() = 'a40a23f2-cee1-47b9-806c-21bd60186d5e');
create policy "reports admin traité" on public.reports for update to authenticated
  using (auth.uid() = 'a40a23f2-cee1-47b9-806c-21bd60186d5e');

-- 7. Vues (statistiques) : lues par destinataire, jamais chargées en bloc
create index if not exists items_to_kind_idx on public.items(to_user, kind);

-- 8. Candidatures et invitations : seul le destinataire répond (2026-12-21)
create or replace function public.items_protege() returns trigger
language plpgsql set search_path = '' as $$
declare
  moi uuid := auth.uid();
  createur uuid;
  invite uuid;
begin
  -- depuis le tableau de bord Supabase : aucune limite
  if moi is null then return new; end if;

  if tg_op = 'UPDATE' then
    -- un contenu ne change jamais de type ni de propriétaire
    new.id := old.id; new.kind := old.kind; new.owner := old.owner;
    if old.kind = 'applications' then
      new.to_user := old.to_user;
      new.created_at := old.created_at;
      if moi = old.to_user and moi <> old.owner and new.data->>'status' in ('acceptee', 'refusee') then
        -- le destinataire ne change que sa réponse
        new.data := old.data || jsonb_build_object('status', new.data->'status', 'decidedAt', new.data->'decidedAt');
      else
        new.data := old.data;
      end if;
    end if;
    return new;
  end if;

  if new.kind <> 'applications' then return new; end if;
  -- déjà en ligne (l'appli renvoie parfois un contenu existant) : les règles ci-dessus s'appliquent
  if exists (select 1 from public.items i where i.id = new.id) then return new; end if;

  select i.owner into createur from public.items i
    where i.id = (new.data->>'projectId')::bigint and i.kind = 'projects';
  select p.id into invite from public.profiles p
    where p.num = (new.data->>'profileId')::bigint;
  -- projet ou profil disparu, ou candidature à son propre projet : ignorée
  if createur is null or invite is null or createur = invite then return null; end if;

  if new.data->>'origin' = 'invitation' then
    if new.owner <> createur then return null; end if;
    new.to_user := invite;
  else
    if new.owner <> invite then return null; end if;
    new.to_user := createur;
  end if;
  new.data := (new.data - 'decidedAt') || '{"status":"attente"}'::jsonb;
  return new;
end $$;

drop trigger if exists items_protege on public.items;
create trigger items_protege before insert or update on public.items
  for each row execute function public.items_protege();
