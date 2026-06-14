-- ExTrain – DANGER: wipes all ExTrain tables, policies, the signup trigger and
-- enum types in the public schema, so schema.sql can be re-run from scratch.
--
-- Use this ONLY in development. It permanently deletes all rows in these tables.
-- Run order:  reset.sql  ->  schema.sql  ->  seed_exercises.sql

-- Signup trigger + function (on auth.users)
drop trigger if exists on_auth_user_created on auth.users;
drop function if exists public.handle_new_user();

-- Tables (cascade removes dependent policies, indexes and FKs)
drop table if exists food_entries cascade;
drop table if exists body_measurements cascade;
drop table if exists workout_sets cascade;
drop table if exists workout_exercises cascade;
drop table if exists workouts cascade;
drop table if exists routine_exercises cascade;
drop table if exists routines cascade;
drop table if exists exercises cascade;
drop table if exists profiles cascade;

-- Enum types
drop type if exists units cascade;
drop type if exists goal cascade;
drop type if exists experience cascade;
drop type if exists split_type cascade;
drop type if exists meal cascade;
drop type if exists set_type cascade;
drop type if exists muscle_group cascade;
