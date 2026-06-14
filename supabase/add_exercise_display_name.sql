-- Per-user display name for exercises (alias). Does not change exercises.name or exercise_id.
-- Run in the Supabase SQL editor.

alter table exercise_preferences
    add column if not exists display_name text;
