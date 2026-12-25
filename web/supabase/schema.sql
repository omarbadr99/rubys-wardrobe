-- Ruby's Wardrobe: run this once in your Supabase project
-- (Dashboard > SQL Editor > New query > paste > Run).
-- Every row belongs to the signed-in person; row level security keeps each
-- wardrobe private, so the public anon key is safe in the web app.

create table if not exists pieces (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  kind text not null default 'top',
  category_name text not null default '',
  is_wishlist boolean not null default false,
  brand text not null default '',
  r double precision not null default 0.5,
  g double precision not null default 0.5,
  b double precision not null default 0.5,
  image_path text not null,
  thumb_path text not null,
  created_at timestamptz not null default now()
);

create table if not exists custom_categories (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  name text not null,
  kind text not null default 'top',
  created_at timestamptz not null default now()
);

create table if not exists lookbooks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  name text not null,
  created_at timestamptz not null default now()
);

create table if not exists looks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  lookbook_id uuid references lookbooks on delete set null,
  day date,
  created_at timestamptz not null default now()
);

create table if not exists look_pieces (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  look_id uuid not null references looks on delete cascade,
  piece_id uuid not null references pieces on delete cascade,
  x double precision not null,
  y double precision not null,
  scale double precision not null default 1,
  ord integer not null default 0
);

create table if not exists settings (
  user_id uuid primary key default auth.uid() references auth.users on delete cascade,
  all_looks_name text not null default 'All my looks',
  joined_on date not null default current_date
);

create index if not exists look_pieces_look on look_pieces (look_id);
create index if not exists look_pieces_piece on look_pieces (piece_id);

-- Row level security: each person sees and changes only their own rows.
do $$
declare t text;
begin
  foreach t in array array['pieces', 'custom_categories', 'lookbooks', 'looks', 'look_pieces', 'settings'] loop
    execute format('alter table %I enable row level security', t);
    execute format('drop policy if exists "own rows" on %I', t);
    execute format(
      'create policy "own rows" on %I for all using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
  end loop;
end $$;

-- Cutouts: a private bucket; each person can use only their own folder.
insert into storage.buckets (id, name, public)
values ('pieces', 'pieces', false)
on conflict (id) do nothing;

drop policy if exists "own cutouts read" on storage.objects;
drop policy if exists "own cutouts write" on storage.objects;
drop policy if exists "own cutouts update" on storage.objects;
drop policy if exists "own cutouts delete" on storage.objects;

create policy "own cutouts read" on storage.objects for select
  using (bucket_id = 'pieces' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own cutouts write" on storage.objects for insert
  with check (bucket_id = 'pieces' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own cutouts update" on storage.objects for update
  using (bucket_id = 'pieces' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own cutouts delete" on storage.objects for delete
  using (bucket_id = 'pieces' and (storage.foldername(name))[1] = auth.uid()::text);
