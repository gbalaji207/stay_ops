-- Expense Module — storage bucket
-- Paste into Supabase SQL Editor and run once, after 001_expense_module_tables.sql.
--
-- Shared bucket "attachments", reusable by future modules. Path convention:
--   {property_id}/expense/{expense_id}/{uuid}-{filename}
--
-- Bucket is private (public = false) — files are read via the anon key + the
-- policies below (storage.from('attachments').download / createSignedUrl),
-- not via public URLs. storage.objects always has RLS enabled in Supabase
-- (it cannot be turned off), so unlike the app tables this needs explicit
-- permissive policies to match the "anon key has unrestricted access" pattern
-- used everywhere else in this project.

insert into storage.buckets (id, name, public)
values ('attachments', 'attachments', false)
on conflict (id) do nothing;

drop policy if exists "attachments bucket - select" on storage.objects;
create policy "attachments bucket - select"
  on storage.objects for select
  to anon, authenticated
  using (bucket_id = 'attachments');

drop policy if exists "attachments bucket - insert" on storage.objects;
create policy "attachments bucket - insert"
  on storage.objects for insert
  to anon, authenticated
  with check (bucket_id = 'attachments');

drop policy if exists "attachments bucket - update" on storage.objects;
create policy "attachments bucket - update"
  on storage.objects for update
  to anon, authenticated
  using (bucket_id = 'attachments')
  with check (bucket_id = 'attachments');

drop policy if exists "attachments bucket - delete" on storage.objects;
create policy "attachments bucket - delete"
  on storage.objects for delete
  to anon, authenticated
  using (bucket_id = 'attachments');
