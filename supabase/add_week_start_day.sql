-- ExTrain – user-configurable week start day for weekly nutrition totals.
-- 1 = Sunday … 7 = Saturday (matches Calendar.Component.weekday).

alter table profiles add column if not exists week_start_day smallint check (week_start_day between 1 and 7);
