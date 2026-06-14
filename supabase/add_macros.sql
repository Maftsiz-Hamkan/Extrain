-- ExTrain – adds macronutrient columns (grams) to food_entries.
-- Run this once in the Supabase SQL editor. Safe to re-run (idempotent).

alter table food_entries add column if not exists protein_g numeric;
alter table food_entries add column if not exists carbs_g   numeric;
alter table food_entries add column if not exists fat_g     numeric;
