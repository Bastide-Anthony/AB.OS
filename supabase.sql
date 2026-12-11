-- AB.OS : à coller dans Supabase > SQL Editor (éditeur vide), puis "Run". Peut être relancé sans risque.
-- Crée les dossiers, les fichiers, les validations du calendrier,
-- et protège tout : chaque compte ne voit que ses propres données.

create table if not exists public.folders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  parent_id uuid references public.folders(id) on delete cascade,
  name text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.files (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  folder_id uuid references public.folders(id) on delete set null,
  name text not null,
  path text not null,
  size bigint,
  type text,
  created_at timestamptz not null default now()
);

create table if not exists public.checks (
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  day date not null,
  data jsonb not null default '{}',
  primary key (user_id, day)
);

alter table public.folders enable row level security;
alter table public.files enable row level security;
alter table public.checks enable row level security;

grant select, insert, update, delete on public.folders, public.files, public.checks to authenticated;

drop policy if exists "mes dossiers" on public.folders;
create policy "mes dossiers" on public.folders for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "mes fichiers" on public.files;
create policy "mes fichiers" on public.files for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "mes validations" on public.checks;
create policy "mes validations" on public.checks for all to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

insert into storage.buckets (id, name, public, file_size_limit)
values ('docs', 'docs', false, 52428800)
on conflict (id) do nothing;

drop policy if exists "docs lire" on storage.objects;
create policy "docs lire" on storage.objects for select to authenticated
  using (bucket_id = 'docs' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "docs ajouter" on storage.objects;
create policy "docs ajouter" on storage.objects for insert to authenticated
  with check (bucket_id = 'docs' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "docs modifier" on storage.objects;
create policy "docs modifier" on storage.objects for update to authenticated
  using (bucket_id = 'docs' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "docs supprimer" on storage.objects;
create policy "docs supprimer" on storage.objects for delete to authenticated
  using (bucket_id = 'docs' and (storage.foldername(name))[1] = auth.uid()::text);
