-- Koolab : protège les candidatures et les invitations.
-- À coller dans Supabase > SQL Editor > New query, puis cliquer sur "Run". Peut être relancé sans risque.
-- Seule la personne qui reçoit une candidature ou une invitation peut l'accepter ou la refuser.
begin;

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

commit;
