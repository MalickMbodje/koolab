-- Koolab : stockage des photos et vidéos (Supabase Storage)
-- À coller dans Supabase > SQL Editor > New query, puis cliquer sur "Run".
-- Peut être relancé sans risque.

-- 1. Le dossier "media" : lisible par tous via son lien, 50 Mo max par fichier
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('media', 'media', true, 52428800,
        array['image/jpeg','image/png','image/gif','image/webp','video/mp4','video/quicktime','video/webm',
              'audio/mpeg','audio/mp4','audio/aac','audio/x-m4a','audio/wav','audio/x-wav'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- 2. Sécurité : chacun n'envoie et ne supprime que dans son propre dossier (<id du compte>/...)
drop policy if exists "media : envoyer dans mon dossier" on storage.objects;
drop policy if exists "media : modifier mes fichiers" on storage.objects;
drop policy if exists "media : supprimer mes fichiers" on storage.objects;

create policy "media : envoyer dans mon dossier" on storage.objects for insert to authenticated
  with check (bucket_id = 'media' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "media : modifier mes fichiers" on storage.objects for update to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "media : supprimer mes fichiers" on storage.objects for delete to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = auth.uid()::text);

-- Lister ses propres fichiers (nécessaire pour les effacer quand on supprime son compte)
drop policy if exists "media : lister mes fichiers" on storage.objects;
create policy "media : lister mes fichiers" on storage.objects for select to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = auth.uid()::text);
