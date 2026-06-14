-- ExTrain – Postgres schema (idempotent)
-- Run in the Supabase SQL editor. Safe to run multiple times.

-- =========================================================
-- Extensions
-- =========================================================
create extension if not exists "pgcrypto";

-- =========================================================
-- Enums
-- =========================================================
do $$ begin create type units as enum ('kg', 'lbs'); exception when duplicate_object then null; end $$;
do $$ begin create type goal as enum ('lose_fat', 'build_muscle', 'get_stronger', 'maintain'); exception when duplicate_object then null; end $$;
do $$ begin create type experience as enum ('beginner', 'intermediate', 'advanced'); exception when duplicate_object then null; end $$;
do $$ begin create type split_type as enum ('full_body', 'upper_lower', 'push_pull_legs', 'custom'); exception when duplicate_object then null; end $$;
do $$ begin create type meal as enum ('breakfast', 'lunch', 'dinner', 'snack'); exception when duplicate_object then null; end $$;
do $$ begin create type set_type as enum ('normal', 'warmup', 'drop', 'failure'); exception when duplicate_object then null; end $$;
do $$ begin create type muscle_group as enum ('chest','back','shoulders','legs','biceps','triceps','core','glutes','full_body','cardio'); exception when duplicate_object then null; end $$;

-- =========================================================
-- Tables
-- =========================================================

create table if not exists profiles (
    id uuid primary key references auth.users (id) on delete cascade,
    display_name text,
    units units not null default 'kg',
    goal goal,
    experience experience,
    days_per_week int,
    equipment text[],
    body_weight numeric,
    height numeric,
    age int,
    daily_calorie_goal int default 2200,
    week_start_day smallint check (week_start_day between 1 and 7),
    onboarded boolean not null default false,
    created_at timestamptz not null default now()
);

create table if not exists exercises (
    id uuid primary key default gen_random_uuid(),
    name text not null,
    muscle_group muscle_group not null,
    equipment text,
    instructions text,
    is_system boolean not null default false,
    owner_id uuid references auth.users (id) on delete cascade,
    created_at timestamptz not null default now()
);
create index if not exists exercises_owner_idx on exercises (owner_id);

create table if not exists routines (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null references auth.users (id) on delete cascade,
    name text not null,
    notes text,
    split_type split_type,
    created_at timestamptz not null default now()
);
create index if not exists routines_owner_idx on routines (owner_id);

create table if not exists routine_exercises (
    id uuid primary key default gen_random_uuid(),
    routine_id uuid not null references routines (id) on delete cascade,
    exercise_id uuid not null references exercises (id) on delete cascade,
    position int not null default 0,
    target_sets int,
    target_reps int,
    target_weight numeric,
    rest_seconds int,
    unique (routine_id, exercise_id)
);
create index if not exists routine_exercises_routine_idx on routine_exercises (routine_id);

create table if not exists workouts (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null references auth.users (id) on delete cascade,
    name text,
    notes text,
    routine_id uuid references routines (id) on delete set null,
    started_at timestamptz not null default now(),
    ended_at timestamptz,
    duration_seconds int,
    total_volume numeric,
    paused_at timestamptz,
    paused_seconds int not null default 0
);
create index if not exists workouts_owner_idx on workouts (owner_id);
create index if not exists workouts_started_idx on workouts (started_at desc);

create table if not exists workout_exercises (
    id uuid primary key default gen_random_uuid(),
    workout_id uuid not null references workouts (id) on delete cascade,
    exercise_id uuid not null references exercises (id) on delete cascade,
    position int not null default 0,
    notes text
);
create index if not exists workout_exercises_workout_idx on workout_exercises (workout_id);
create index if not exists workout_exercises_exercise_idx on workout_exercises (exercise_id);

create table if not exists workout_sets (
    id uuid primary key default gen_random_uuid(),
    workout_exercise_id uuid not null references workout_exercises (id) on delete cascade,
    set_index int not null default 0,
    weight numeric,
    reps int,
    rpe numeric,
    set_type set_type not null default 'normal',
    completed boolean not null default false
);
create index if not exists workout_sets_we_idx on workout_sets (workout_exercise_id);

create table if not exists body_measurements (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null references auth.users (id) on delete cascade,
    weight numeric,
    body_fat numeric,
    notes text,
    measured_at timestamptz not null default now()
);
create index if not exists body_measurements_owner_idx on body_measurements (owner_id);

create table if not exists food_entries (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null references auth.users (id) on delete cascade,
    meal meal not null,
    name text not null,
    quantity text,
    calories int not null default 0,
    protein_g numeric,
    carbs_g numeric,
    fat_g numeric,
    consumed_at timestamptz not null default now()
);
create index if not exists food_entries_owner_idx on food_entries (owner_id);
create index if not exists food_entries_consumed_idx on food_entries (consumed_at);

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

create table if not exists exercise_preferences (
    owner_id uuid not null references auth.users (id) on delete cascade,
    exercise_id uuid not null references exercises (id) on delete cascade,
    rest_seconds int not null default 90 check (rest_seconds > 0),
    display_name text,
    updated_at timestamptz not null default now(),
    primary key (owner_id, exercise_id)
);
create index if not exists exercise_preferences_owner_idx on exercise_preferences (owner_id);

-- =========================================================
-- Row Level Security
-- =========================================================
alter table profiles          enable row level security;
alter table exercises         enable row level security;
alter table routines          enable row level security;
alter table routine_exercises enable row level security;
alter table workouts          enable row level security;
alter table workout_exercises enable row level security;
alter table workout_sets      enable row level security;
alter table body_measurements enable row level security;
alter table food_entries      enable row level security;
alter table favorite_meals    enable row level security;
alter table exercise_preferences enable row level security;

-- profiles: only the owner.
drop policy if exists profiles_select on profiles;
create policy profiles_select on profiles for select using (id = auth.uid());
drop policy if exists profiles_insert on profiles;
create policy profiles_insert on profiles for insert with check (id = auth.uid());
drop policy if exists profiles_update on profiles;
create policy profiles_update on profiles for update using (id = auth.uid()) with check (id = auth.uid());
drop policy if exists profiles_delete on profiles;
create policy profiles_delete on profiles for delete using (id = auth.uid());

-- exercises: system exercises readable by all authenticated users; own otherwise.
drop policy if exists exercises_select on exercises;
create policy exercises_select on exercises for select
    using (is_system = true or owner_id = auth.uid());
drop policy if exists exercises_insert on exercises;
create policy exercises_insert on exercises for insert
    with check (owner_id = auth.uid() and is_system = false);
drop policy if exists exercises_update on exercises;
create policy exercises_update on exercises for update
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists exercises_delete on exercises;
create policy exercises_delete on exercises for delete using (owner_id = auth.uid());

-- routines: owner only.
drop policy if exists routines_all on routines;
create policy routines_all on routines for all
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- routine_exercises: scoped through the parent routine.
drop policy if exists routine_exercises_all on routine_exercises;
create policy routine_exercises_all on routine_exercises for all
    using (exists (select 1 from routines r where r.id = routine_id and r.owner_id = auth.uid()))
    with check (exists (select 1 from routines r where r.id = routine_id and r.owner_id = auth.uid()));

-- workouts: owner only.
drop policy if exists workouts_all on workouts;
create policy workouts_all on workouts for all
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- workout_exercises: scoped through the parent workout.
drop policy if exists workout_exercises_all on workout_exercises;
create policy workout_exercises_all on workout_exercises for all
    using (exists (select 1 from workouts w where w.id = workout_id and w.owner_id = auth.uid()))
    with check (exists (select 1 from workouts w where w.id = workout_id and w.owner_id = auth.uid()));

-- workout_sets: scoped through workout_exercise -> workout.
drop policy if exists workout_sets_all on workout_sets;
create policy workout_sets_all on workout_sets for all
    using (exists (
        select 1 from workout_exercises we
        join workouts w on w.id = we.workout_id
        where we.id = workout_exercise_id and w.owner_id = auth.uid()))
    with check (exists (
        select 1 from workout_exercises we
        join workouts w on w.id = we.workout_id
        where we.id = workout_exercise_id and w.owner_id = auth.uid()));

-- body_measurements: owner only.
drop policy if exists body_measurements_all on body_measurements;
create policy body_measurements_all on body_measurements for all
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- food_entries: owner only.
drop policy if exists food_entries_all on food_entries;
create policy food_entries_all on food_entries for all
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- favorite_meals: owner only.
drop policy if exists favorite_meals_all on favorite_meals;
create policy favorite_meals_all on favorite_meals for all
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- exercise_preferences: owner only.
drop policy if exists exercise_preferences_all on exercise_preferences;
create policy exercise_preferences_all on exercise_preferences for all
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- =========================================================
-- Auto-create a profile row on signup
-- =========================================================
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
    insert into public.profiles (id, display_name)
    values (new.id, coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)))
    on conflict (id) do nothing;
    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
    after insert on auth.users
    for each row execute function public.handle_new_user();
