-- Per-exercise rest timer defaults (persist across workouts and routines).
-- Run in the Supabase SQL editor.

create table if not exists exercise_preferences (
    owner_id uuid not null references auth.users (id) on delete cascade,
    exercise_id uuid not null references exercises (id) on delete cascade,
    rest_seconds int not null default 90 check (rest_seconds > 0),
    display_name text,
    updated_at timestamptz not null default now(),
    primary key (owner_id, exercise_id)
);
create index if not exists exercise_preferences_owner_idx on exercise_preferences (owner_id);

alter table exercise_preferences enable row level security;

drop policy if exists exercise_preferences_all on exercise_preferences;
create policy exercise_preferences_all on exercise_preferences for all
    using (owner_id = auth.uid()) with check (owner_id = auth.uid());
