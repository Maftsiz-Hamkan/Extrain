-- Favorite meal templates (run in Supabase SQL editor)

create table if not exists favorite_meals (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null references auth.users (id) on delete cascade,
    name text not null,
    quantity text,
    calories int not null default 0,
    protein_g numeric,
    carbs_g numeric,
    fat_g numeric,
    sort_order int not null default 0,
    created_at timestamptz not null default now()
);
create index if not exists favorite_meals_owner_idx on favorite_meals (owner_id);

alter table favorite_meals enable row level security;

drop policy if exists favorite_meals_all on favorite_meals;
create policy favorite_meals_all on favorite_meals for all
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());
