-- Notifications for what matters most, and none for what does not.
--
-- New: a used promise, a reaction, a visit, special dates, cards that wait for
-- you, and a partner having a hard time. Gone: outfits and good morning.

create extension if not exists pg_net with schema extensions;

-- 1. Who receives it -------------------------------------------------------

-- Someone who said good night should not be woken by a kiss. Without a word
-- from them, only hours they chose themselves count.
create or replace function public.push_quiet(
  p_couple uuid,
  p_user uuid,
  p_at timestamptz
) returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_last text;
  v_zone text;
  v_hours jsonb;
  v_minute int;
  v_wake int;
  v_bed int;
begin
  select s.signal_type into v_last
  from public.connection_signals s
  where s.couple_id = p_couple and s.user_id = p_user
    and s.signal_type in ('goodNight', 'goodMorning')
    and s.created_at > p_at - interval '10 hours'
    and s.created_at <= p_at + interval '5 minutes'
  order by s.created_at desc
  limit 1;
  if found then
    return v_last = 'goodNight';
  end if;
  select p.timezone, p.day_hours into v_zone, v_hours
  from public.profiles p where p.id = p_user;
  if v_hours is null then
    return false;
  end if;
  v_minute := extract(hour from p_at at time zone v_zone) * 60
    + extract(minute from p_at at time zone v_zone);
  v_wake := coalesce((v_hours ->> 'wake')::int, 480);
  v_bed := coalesce((v_hours ->> 'sleep')::int, 1380);
  return case
    when v_wake = v_bed then false
    when v_wake < v_bed then not (v_minute >= v_wake and v_minute < v_bed)
    else v_minute >= v_bed and v_minute < v_wake
  end;
exception when others then
  -- Hours or a time zone nobody can read keep nobody quiet.
  return false;
end;
$$;

create or replace function public.push_tokens(p_user uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(t.token), '{}')
  from (
    select d.token from public.push_devices d where d.user_id = p_user
    union
    select p.fcm_token from public.profiles p
    where p.id = p_user and p.fcm_token is not null
  ) t;
$$;

-- 2. What they just did ----------------------------------------------------

-- Used and reacted to before today: known already.
insert into public.push_log (key)
select 'used:' || id from public.promises where used_at is not null
union all
select 'reaction:' || id from public.daily_photos
where reaction_emoji is not null and date > current_date - 5
on conflict (key) do nothing;

/*
 * The app only says that something happened. This looks up what the signed-in
 * person really did, marks it as announced, and returns what the notification
 * needs. Null means there is nothing to announce.
 */
create or replace function public.claim_push(
  p_sender uuid,
  p_table text,
  p_type text default null,
  p_ack text default null
) returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_couple uuid;
  v_partner uuid;
  v_today date := (now() at time zone 'utc')::date;
  v_kind text;
  v_facts jsonb;
  v_name text;
  r record;
begin
  select c.id, case when c.bear_id = p_sender then c.bunny_id else c.bear_id end
  into v_couple, v_partner
  from public.couples c
  where p_sender in (c.bear_id, c.bunny_id) and c.bunny_id is not null
  limit 1;
  if v_couple is null then
    return null;
  end if;

  if p_table = 'love_drops' then
    v_kind := 'love';
    -- Two kisses in a hurry are two calls. Each takes the next one.
    loop
      select d.id, d.type, d.message, d.emoji into r
      from public.love_drops d
      where d.couple_id = v_couple
        and d.sender_id = p_sender
        and d.created_at > now() - interval '5 minutes'
        and (p_type is null or d.type = p_type)
        and not exists (
          select 1 from public.push_log l where l.key = 'love:' || d.id
        )
      order by d.created_at
      limit 1;
      if not found then
        return null;
      end if;
      insert into public.push_log (key) values ('love:' || r.id)
      on conflict do nothing;
      exit when found;
    end loop;
    v_facts := jsonb_build_object(
      'id', r.id,
      'type', r.type,
      'text', left(r.message, 240),
      'emoji', left(r.emoji, 16),
      'count', (
        select count(*) from public.love_drops d
        where d.couple_id = v_couple and d.sender_id = p_sender
          and d.type = r.type and d.created_at > now() - interval '30 minutes'
      )
    );

  elsif p_table = 'voice_drops' then
    v_kind := 'voice';
    loop
      select d.id, d.duration_ms into r
      from public.voice_drops d
      where d.couple_id = v_couple
        and d.sender_id = p_sender
        and d.created_at > now() - interval '5 minutes'
        and not exists (
          select 1 from public.push_log l where l.key = 'voice:' || d.id
        )
      order by d.created_at
      limit 1;
      if not found then
        return null;
      end if;
      insert into public.push_log (key) values ('voice:' || r.id)
      on conflict do nothing;
      exit when found;
    end loop;
    v_facts := jsonb_build_object(
      'id', r.id, 'seconds', greatest(1, round(r.duration_ms / 1000.0)::int));

  elsif p_table = 'connection_signals' and coalesce(p_ack, 'pending') <> 'pending' then
    v_kind := 'reply';
    select s.id, s.signal_type, s.status into r
    from public.connection_signals s
    where s.couple_id = v_couple
      and s.user_id = v_partner
      and s.acknowledged_by = p_sender
      and s.status = p_ack
      and s.created_at > now() - interval '1 day'
    order by s.created_at desc
    limit 1;
    if not found then
      return null;
    end if;
    insert into public.push_log (key) values ('reply:' || r.id || ':' || r.status)
    on conflict do nothing;
    if not found then
      return null;
    end if;
    v_facts := jsonb_build_object('type', r.signal_type, 'answer', r.status);

  elsif p_table = 'connection_signals' then
    select s.id, s.signal_type into r
    from public.connection_signals s
    where s.couple_id = v_couple
      and s.user_id = p_sender
      and s.created_at > now() - interval '5 minutes'
      and (p_type is null or s.signal_type = p_type)
    order by s.created_at desc
    limit 1;
    if not found then
      return null;
    end if;
    v_kind := case
      when r.signal_type in ('text', 'call', 'video_call') then 'talk'
      when r.signal_type = 'goodNight' then 'sleep'
      when r.signal_type = 'nudge' then 'nudge'
    end;
    if v_kind is null then
      return null;
    end if;
    if v_kind = 'nudge' and exists (
      select 1
      from public.connection_signals s
      join public.push_log l on l.key = 'signal:' || s.id
      where s.couple_id = v_couple and s.user_id = p_sender
        and s.signal_type = 'nudge' and s.id <> r.id
        and s.created_at > now() - interval '10 minutes'
    ) then
      return null;
    end if;
    insert into public.push_log (key) values ('signal:' || r.id)
    on conflict do nothing;
    if not found then
      return null;
    end if;
    v_facts := jsonb_build_object('type', r.signal_type);
    if v_kind = 'nudge' then
      -- Only what is really still open. Nothing open, nothing to remind of.
      select v_facts || jsonb_build_object(
        'question', (
          select left(q.question, 200) from public.daily_connections q
          where q.couple_id = v_couple and q.date = v_today
            and not exists (
              select 1 from public.daily_answers a
              where a.daily_connection_id = q.id and a.user_id = v_partner
                and btrim(a.answer) <> ''
            )
        ),
        'photo', not exists (
          select 1 from public.daily_photos p
          where p.couple_id = v_couple and p.user_id = v_partner
            and p.date = v_today
        )
      ) into v_facts;
      if v_facts ->> 'question' is null and not (v_facts ->> 'photo')::boolean then
        return null;
      end if;
    end if;

  elsif p_table = 'daily_answers' then
    v_kind := 'answer';
    select a.id, q.question, exists (
      select 1 from public.daily_answers b
      where b.daily_connection_id = q.id and b.user_id = v_partner
        and btrim(b.answer) <> ''
    ) as both_in into r
    from public.daily_answers a
    join public.daily_connections q on q.id = a.daily_connection_id
    where q.couple_id = v_couple and a.user_id = p_sender
      and btrim(a.answer) <> '' and q.date between v_today - 1 and v_today
    order by q.date desc
    limit 1;
    if not found then
      return null;
    end if;
    insert into public.push_log (key) values ('answer:' || r.id)
    on conflict do nothing;
    if not found then
      return null;
    end if;
    v_facts := jsonb_build_object('question', left(r.question, 200), 'both', r.both_in);

  elsif p_table = 'daily_photos' then
    v_kind := 'photo';
    select p.id, exists (
      select 1 from public.daily_photos b
      where b.couple_id = v_couple and b.user_id = v_partner and b.date = p.date
    ) as both_in into r
    from public.daily_photos p
    where p.couple_id = v_couple and p.user_id = p_sender
      and p.date between v_today - 1 and v_today
    order by p.date desc
    limit 1;
    if not found then
      return null;
    end if;
    -- A new picture for the same day keeps its id, so it stays quiet.
    insert into public.push_log (key) values ('photo:' || r.id)
    on conflict do nothing;
    if not found then
      return null;
    end if;
    v_facts := jsonb_build_object('both', r.both_in);

  elsif p_table = 'promises' then
    v_kind := 'used';
    select p.id, p.body into r
    from public.promises p
    where p.couple_id = v_couple and p.giver_id = v_partner
      and p.used_at > now() - interval '1 day'
      and not exists (
        select 1 from public.push_log l where l.key = 'used:' || p.id
      )
    order by p.used_at desc
    limit 1;
    if not found then
      return null;
    end if;
    insert into public.push_log (key) values ('used:' || r.id)
    on conflict do nothing;
    if not found then
      return null;
    end if;
    v_facts := jsonb_build_object('id', r.id, 'text', r.body);

  elsif p_table = 'photo_reactions' then
    v_kind := 'reaction';
    -- The first reaction to a photo. Picking another emoji stays quiet.
    select p.id, p.reaction_emoji into r
    from public.daily_photos p
    where p.couple_id = v_couple and p.user_id = v_partner
      and p.reaction_emoji is not null and p.date >= v_today - 3
      and not exists (
        select 1 from public.push_log l where l.key = 'reaction:' || p.id
      )
    order by p.date desc
    limit 1;
    if not found then
      return null;
    end if;
    insert into public.push_log (key) values ('reaction:' || r.id)
    on conflict do nothing;
    if not found then
      return null;
    end if;
    v_facts := jsonb_build_object('emoji', left(r.reaction_emoji, 16));

  else
    return null;
  end if;

  select p.display_name into v_name from public.profiles p where p.id = p_sender;
  return jsonb_build_object(
    'kind', v_kind,
    'name', v_name,
    'quiet', public.push_quiet(v_couple, v_partner, now()),
    'tokens', to_jsonb(public.push_tokens(v_partner)),
    'facts', v_facts);
end;
$$;

-- 3. What the clock brings -------------------------------------------------

create or replace function public.clock_in(p_zone text, p_at timestamptz)
returns timestamp
language plpgsql
stable
set search_path = ''
as $$
begin
  return p_at at time zone coalesce(p_zone, 'UTC');
exception when others then
  return p_at at time zone 'UTC';
end;
$$;

/*
 * Everything that should be said at [p_at], once for each key. A key may come
 * back after [again]. Apart from a hard mood, it waits until the receiver is
 * up, between 9:00 and 21:30 where they are.
 */
create or replace function public.due_reminders(p_at timestamptz default now())
returns table (
  key text,
  couple uuid,
  receiver uuid,
  partner uuid,
  kind text,
  facts jsonb,
  again interval
)
language sql
stable
security definer
set search_path = ''
as $$
  with people as (
    select
      c.id as couple,
      side.me,
      side.partner,
      l.clock::date as day,
      extract(hour from l.clock) * 60 + extract(minute from l.clock) as minute,
      (p_at at time zone 'utc')::date as shared_day,
      extract(hour from p_at at time zone 'utc') as shared_hour
    from public.couples c
    cross join lateral (
      values (c.bear_id, c.bunny_id), (c.bunny_id, c.bear_id)
    ) as side (me, partner)
    join public.profiles p on p.id = side.me
    cross join lateral (select public.clock_in(p.timezone, p_at) as clock) l
    where c.bear_id is not null and c.bunny_id is not null
  ),
  up as (
    select * from people p
    where p.minute between 540 and 1290
      and not public.push_quiet(p.couple, p.me, p_at)
  ),
  due as (
    -- The day before they meet. Not when they only just planned it.
    select
      'visit:' || u.couple || ':' || u.me || ':' || v.visit_date as key,
      u.couple, u.me, u.partner,
      'visit' as kind,
      '{}'::jsonb as facts,
      interval '30 days' as again
    from up u
    join public.visits v on v.couple_id = u.couple
    where v.visit_date = u.day + 1
      and v.updated_at < p_at - interval '3 hours'

    union all
    -- The evening after, until they kept their page. "Still together" moves it.
    select
      'after:' || u.couple || ':' || u.me || ':' || u.day,
      u.couple, u.me, u.partner, 'after', '{}'::jsonb, interval '30 days'
    from up u
    join public.visits v on v.couple_id = u.couple
    where u.day = greatest(v.visit_date + 1, v.ask_after)
      and u.minute >= 1080
      and not exists (
        select 1
        from public.meetings m
        join public.meeting_photos mine
          on mine.meeting_id = m.id and mine.user_id = u.me
        where m.couple_id = u.couple and m.met_on = v.visit_date
      )

    union all
    -- Birthdays and anniversaries, on the day and the day before. The 29th of
    -- February becomes the 28th in other years.
    select
      'date:' || d.id || ':' || u.me || ':' || t.day
        || case when t.day > u.day then ':before' else '' end,
      u.couple, u.me, u.partner, 'date',
      jsonb_build_object(
        'id', d.id,
        'date', d.kind,
        'mine', d.person_id is not distinct from u.me,
        'title', d.title,
        'tomorrow', t.day > u.day,
        'years', extract(year from t.day)::int - extract(year from d.day)::int
      ),
      interval '30 days'
    from up u
    join public.special_dates d on d.couple_id = u.couple
    cross join lateral (values (u.day), (u.day + 1)) as t (day)
    where (d.day + make_interval(
        years => extract(year from t.day)::int - extract(year from d.day)::int
      ))::date = t.day
      and t.day >= d.day
      and d.created_at < p_at - interval '3 hours'
      and (
        t.day = u.day
        or d.kind = 'anniversary'
        or (d.kind = 'birthday' and d.person_id <> u.me)
      )

    union all
    -- Their card is in and yours is not. Once a day, in the evening, or in the
    -- last hours of the shared day where that ends before the evening.
    select
      'turn:' || u.couple || ':' || u.me || ':' || u.shared_day,
      u.couple, u.me, u.partner, 'turn',
      jsonb_build_object('question', q.question, 'photo', ph.waits),
      interval '30 days'
    from up u
    left join lateral (
      select left(c.question, 200) as question
      from public.daily_connections c
      join public.daily_answers a
        on a.daily_connection_id = c.id and a.user_id = u.partner
      where c.couple_id = u.couple and c.date = u.shared_day
        and btrim(a.answer) <> ''
        and a.created_at < p_at - interval '3 hours'
        and not exists (
          select 1 from public.daily_answers mine
          where mine.daily_connection_id = c.id and mine.user_id = u.me
            and btrim(mine.answer) <> ''
        )
      limit 1
    ) q on true
    cross join lateral (
      select exists (
        select 1 from public.daily_photos theirs
        where theirs.couple_id = u.couple and theirs.user_id = u.partner
          and theirs.date = u.shared_day
          and theirs.created_at < p_at - interval '3 hours'
      ) and not exists (
        select 1 from public.daily_photos mine
        where mine.couple_id = u.couple and mine.user_id = u.me
          and mine.date = u.shared_day
      ) as waits
    ) ph
    where ((u.minute >= 1140 and u.shared_hour >= 6) or u.shared_hour >= 21)
      and (q.question is not null or ph.waits)
      -- They were just reminded, by the one who waits.
      and not exists (
        select 1 from public.connection_signals s
        where s.couple_id = u.couple and s.user_id = u.partner
          and s.signal_type = 'nudge'
          and s.created_at > p_at - interval '3 hours'
      )
      -- Together, there is better to do.
      and not exists (
        select 1 from public.visits v
        where v.couple_id = u.couple
          and u.day between v.visit_date
            and greatest(v.visit_date, v.ask_after - 1)
      )

    union all
    -- After five minutes, so a slip of the finger or holding hands can still
    -- take it back. Not when the receiver already sent something.
    select
      'mood:' || p.partner,
      p.couple, p.me, p.partner, 'mood',
      jsonb_build_object('mood', m.mood),
      interval '6 hours'
    from people p
    join public.moods m on m.couple_id = p.couple and m.user_id = p.partner
    where m.mood in ('Sad', 'Devastated', 'Angry')
      and m.updated_at between p_at - interval '1 hour'
        and p_at - interval '5 minutes'
      and not exists (
        select 1 from public.love_drops d
        where d.couple_id = p.couple and d.sender_id = p.me
          and d.created_at > m.updated_at
      )
      and not exists (
        select 1 from public.voice_drops d
        where d.couple_id = p.couple and d.sender_id = p.me
          and d.created_at > m.updated_at
      )
  )
  select d.key, d.couple, d.me, d.partner, d.kind, d.facts, d.again
  from due d
  where cardinality(public.push_tokens(d.me)) > 0
    and not exists (
      select 1 from public.push_log l
      where l.key = d.key and l.sent_at > p_at - d.again
    );
$$;

-- Only the schedule below knows this. All it can do is ask for what is due.
do $$
begin
  if not exists (select 1 from vault.secrets where name = 'reminders_secret') then
    perform vault.create_secret(
      replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
      'reminders_secret',
      'Lets the database call the push-reminders function'
    );
  end if;
end;
$$;

-- Marks everything due as announced and returns it. Null for a wrong secret.
create or replace function public.claim_reminders(
  p_secret text,
  p_at timestamptz default now()
) returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_all jsonb := '[]'::jsonb;
  r record;
begin
  if p_secret is null or not exists (
    select 1 from vault.decrypted_secrets s
    where s.name = 'reminders_secret' and s.decrypted_secret = p_secret
  ) then
    return null;
  end if;
  for r in select * from public.due_reminders(p_at) loop
    insert into public.push_log as l (key, sent_at) values (r.key, p_at)
    on conflict (key) do update set sent_at = excluded.sent_at
    where l.sent_at <= p_at - r.again;
    if found then
      v_all := v_all || jsonb_build_object(
        'kind', r.kind,
        'name', (select p.display_name from public.profiles p where p.id = r.partner),
        'quiet', public.push_quiet(r.couple, r.receiver, p_at),
        'tokens', to_jsonb(public.push_tokens(r.receiver)),
        'facts', r.facts
      );
    end if;
  end loop;
  return v_all;
end;
$$;

-- Most of the time nothing is due, and then nothing is called.
create or replace function public.send_due_reminders()
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from public.due_reminders()) then
    return;
  end if;
  perform net.http_post(
    url := 'https://vkcoeudqeegnftkytiqd.supabase.co/functions/v1/push-reminders',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-reminders-secret', (
        select s.decrypted_secret from vault.decrypted_secrets s
        where s.name = 'reminders_secret'
      )
    ),
    timeout_milliseconds := 20000
  );
end;
$$;

revoke execute on function public.push_quiet(uuid, uuid, timestamptz)
  from public, anon, authenticated;
revoke execute on function public.push_tokens(uuid)
  from public, anon, authenticated;
revoke execute on function public.clock_in(text, timestamptz)
  from public, anon, authenticated;
revoke execute on function public.due_reminders(timestamptz)
  from public, anon, authenticated;
revoke execute on function public.claim_reminders(text, timestamptz)
  from public, anon, authenticated;
revoke execute on function public.send_due_reminders()
  from public, anon, authenticated;
revoke execute on function public.claim_push(uuid, text, text, text)
  from public, anon, authenticated;
grant execute on function public.claim_reminders(text, timestamptz) to service_role;
grant execute on function public.claim_push(uuid, text, text, text) to service_role;

select cron.schedule(
  'send_due_reminders_job',
  '*/10 * * * *',
  $job$select public.send_due_reminders();$job$
);
