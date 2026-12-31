-- Schedule generate_daily_questions() to run automatically every day.
--
-- Bug fix: daily questions were never generated automatically because the
-- pg_cron job in 07_cron_daily_state.sql was left only as a comment. This
-- migration enables pg_cron and registers the recurring job so a fresh
-- question row is created for every paired couple at 00:00 UTC each day.

create extension if not exists pg_cron;

-- Idempotent: drop any previously registered job before (re)scheduling.
do $$
begin
  if exists (
    select 1 from cron.job where jobname = 'generate_daily_questions_job'
  ) then
    perform cron.unschedule('generate_daily_questions_job');
  end if;
end;
$$;

select cron.schedule(
  'generate_daily_questions_job',
  '0 0 * * *',
  $job$select public.generate_daily_questions();$job$
);

-- Backfill today so the current day has a question immediately after deploy.
-- generate_daily_questions() is a no-op for couples that already have a row.
select public.generate_daily_questions();
