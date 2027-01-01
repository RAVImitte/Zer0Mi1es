-- Notifications nobody can fake, for every phone someone uses, and daily
-- questions that do not come back the next day.

-- 1. Every phone or tablet that should ring -------------------------------

create table if not exists public.push_devices (
  token text primary key check (length(token) between 20 and 4096),
  user_id uuid not null references public.profiles (id) on delete cascade,
  platform text not null default 'android' check (platform in ('android', 'ios')),
  seen_at timestamptz not null default now()
);
create index if not exists push_devices_user_idx on public.push_devices (user_id);

-- Only the functions below touch it.
alter table public.push_devices enable row level security;
revoke all on public.push_devices from anon, authenticated;
grant select, insert, update, delete on public.push_devices to service_role;

-- Older versions of the app keep their one phone in profiles.fcm_token, and
-- clear it there when they sign out. So it is read from there, never copied.

create or replace function public.save_push_device(
  p_token text,
  p_platform text default 'android'
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  -- A phone belongs to whoever signed in on it last.
  insert into public.push_devices (token, user_id, platform)
  values (p_token, me, p_platform)
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform, seen_at = now();
  -- Where older versions of the app kept their one phone.
  update public.profiles set fcm_token = null where fcm_token = p_token;
  delete from public.push_devices d
  where d.user_id = me
    and d.token not in (
      select k.token from public.push_devices k
      where k.user_id = me order by k.seen_at desc limit 10
    );
end;
$$;

create or replace function public.forget_push_device(p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_devices
  where token = p_token and user_id = (select auth.uid());
  update public.profiles set fcm_token = null
  where id = (select auth.uid()) and fcm_token = p_token;
$$;

revoke execute on function public.save_push_device(text, text) from public, anon;
revoke execute on function public.forget_push_device(text) from public, anon;
grant execute on function public.save_push_device(text, text) to authenticated;
grant execute on function public.forget_push_device(text) to authenticated;

-- 2. What may be sent ------------------------------------------------------

-- One line for each thing that was announced, so it is announced once.
create table if not exists public.push_log (
  key text primary key,
  sent_at timestamptz not null default now()
);
create index if not exists push_log_sent_idx on public.push_log (sent_at);
alter table public.push_log enable row level security;
revoke all on public.push_log from anon, authenticated;
grant select, insert, delete on public.push_log to service_role;

-- Whatever is already there was announced the old way. Changing yesterday's
-- photo should not ring now.
insert into public.push_log (key)
select 'photo:' || id from public.daily_photos where created_at > now() - interval '3 days'
union all
select 'outfit:' || id from public.daily_outfits where created_at > now() - interval '3 days'
union all
select 'answer:' || id from public.daily_answers
where created_at > now() - interval '3 days' and btrim(answer) <> ''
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
  v_zone text;
  v_hours jsonb;
  v_quiet boolean := false;
  v_sleep record;
  v_minute int;
  v_wake int;
  v_bed int;
  v_tokens jsonb;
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
      when r.signal_type in ('goodNight', 'goodMorning') then 'sleep'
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

  elsif p_table = 'daily_outfits' then
    v_kind := 'outfit';
    select o.id into r
    from public.daily_outfits o
    where o.couple_id = v_couple and o.user_id = p_sender
      and o.date between v_today - 1 and v_today
    order by o.date desc
    limit 1;
    if not found then
      return null;
    end if;
    insert into public.push_log (key) values ('outfit:' || r.id)
    on conflict do nothing;
    if not found then
      return null;
    end if;
    v_facts := '{}'::jsonb;

  else
    return null;
  end if;

  select p.display_name into v_name from public.profiles p where p.id = p_sender;
  select p.timezone, p.day_hours into v_zone, v_hours
  from public.profiles p where p.id = v_partner;

  -- Someone who said good night should not be woken by a kiss. Without a word
  -- from them, only hours they chose themselves count.
  select s.signal_type into v_sleep
  from public.connection_signals s
  where s.couple_id = v_couple and s.user_id = v_partner
    and s.signal_type in ('goodNight', 'goodMorning')
    and s.created_at > now() - interval '10 hours'
  order by s.created_at desc
  limit 1;
  if found then
    v_quiet := v_sleep.signal_type = 'goodNight';
  elsif v_hours is not null then
    begin
      v_minute := extract(hour from now() at time zone v_zone) * 60
        + extract(minute from now() at time zone v_zone);
      v_wake := coalesce((v_hours ->> 'wake')::int, 480);
      v_bed := coalesce((v_hours ->> 'sleep')::int, 1380);
      v_quiet := case
        when v_wake = v_bed then false
        when v_wake < v_bed then not (v_minute >= v_wake and v_minute < v_bed)
        else v_minute >= v_bed and v_minute < v_wake
      end;
    exception when others then
      v_quiet := false;
    end;
  end if;

  select coalesce(jsonb_agg(t.token), '[]'::jsonb) into v_tokens
  from (
    select d.token from public.push_devices d where d.user_id = v_partner
    union
    select p.fcm_token from public.profiles p
    where p.id = v_partner and p.fcm_token is not null
  ) t;

  return jsonb_build_object(
    'kind', v_kind, 'name', v_name, 'quiet', v_quiet,
    'tokens', v_tokens, 'facts', v_facts);
end;
$$;

-- Phones the app was removed from.
create or replace function public.drop_dead_devices(p_tokens text[])
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_devices where token = any (p_tokens);
  update public.profiles set fcm_token = null where fcm_token = any (p_tokens);
$$;

revoke execute on function public.claim_push(uuid, text, text, text)
  from public, anon, authenticated;
revoke execute on function public.drop_dead_devices(text[])
  from public, anon, authenticated;
grant execute on function public.claim_push(uuid, text, text, text) to service_role;
grant execute on function public.drop_dead_devices(text[]) to service_role;

-- 3. Daily questions -------------------------------------------------------

create unique index if not exists question_pool_text_key
  on public.question_pool (question_text);

-- Picked at random every night, a question could return the next day, and did.
-- Now one they were never asked comes first, then one of the oldest quarter.
-- One couple failing no longer stops the rest either.
create or replace function public.generate_daily_questions()
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  insert into public.daily_connections (couple_id, date, creator_id, question)
  select
    c.id,
    t.today,
    case when (t.today - c.created_at::date) % 2 = 0 then c.bear_id else c.bunny_id end,
    pick.question_text
  from public.couples c
  cross join (select (now() at time zone 'utc')::date as today) t
  cross join lateral (
    select oldest.question_text
    from (
      select q.question_text, max(d.date) as last_asked
      from public.question_pool q
      left join public.daily_connections d
        on d.couple_id = c.id and d.question = q.question_text
      group by q.question_text
      order by max(d.date) nulls first, random()
      limit greatest(1, (select count(*) from public.question_pool) / 4)
    ) oldest
    order by (oldest.last_asked is not null), random()
    limit 1
  ) pick
  where c.bunny_id is not null
    and not exists (
      select 1 from public.daily_connections d
      where d.couple_id = c.id and d.date = t.today
    )
  on conflict (couple_id, date) do nothing;
$$;

-- Anyone could run this without signing in.
revoke execute on function public.generate_daily_questions()
  from public, anon, authenticated;

insert into public.question_pool (question_text) values
  ('What is the first thing we should do when we meet next?'),
  ('Which part of my day do you wish you could see?'),
  ('What do you miss most when we hang up?'),
  ('What would our perfect lazy Sunday look like?'),
  ('Which song would play if we slow danced in the kitchen?'),
  ('What did you think of me the very first time we talked?'),
  ('When did you know this was more than a crush?'),
  ('What is your favorite photo of us, and why?'),
  ('What is a smell that reminds you of me?'),
  ('Which of my jokes is actually funny?'),
  ('What should we cook together the next time we meet?'),
  ('What is one place near you that you can’t wait to show me?'),
  ('If I knocked on your door right now, what would you do first?'),
  ('What is something small I do that calms you down?'),
  ('What is the sweetest message I ever sent you?'),
  ('Which city should we get lost in together?'),
  ('What do you tell your friends about me?'),
  ('What would you put in a box to send me today?'),
  ('What is a habit you picked up from me?'),
  ('What is the best surprise someone ever gave you?'),
  ('What were you doing one hour ago?'),
  ('What does your perfect breakfast in bed look like?'),
  ('Which movie scene feels like us?'),
  ('What nickname do you secretly like?'),
  ('What is one thing you want us to try this year?'),
  ('What is your favorite sound in the world?'),
  ('What would you do with one extra hour every day?'),
  ('Which superpower would help us the most?'),
  ('What is the kindest thing a stranger ever did for you?'),
  ('What did you want to be when you were ten?'),
  ('What is the last thing that made you cry happy tears?'),
  ('Which meal takes you straight back to childhood?'),
  ('What is something you are braver about than you used to be?'),
  ('How do you like to be cheered up after a bad day?'),
  ('What is one thing I could do more often?'),
  ('What makes you feel most like yourself?'),
  ('What is your favorite thing to hear me talk about?'),
  ('What would our home smell like?'),
  ('What color should our front door be?'),
  ('Which holiday do you most want to spend with me?'),
  ('What tradition should we start?'),
  ('What is the best gift that cost nothing?'),
  ('If we had a cafe, what would be on the menu?'),
  ('What would our band be called?'),
  ('What is the silliest thing we have argued about?'),
  ('How can I tell when you need space?'),
  ('How can I tell when you need me?'),
  ('What do you do when you can’t sleep?'),
  ('What is the best part of being far apart?'),
  ('What is the hardest part of being far apart, lately?'),
  ('What helps on the days you miss me most?'),
  ('What is something you learned about yourself this year?'),
  ('Who do you look up to, and why?'),
  ('What is a rule you love to break?'),
  ('What is your most useless talent?'),
  ('What is the best trip you have ever taken?'),
  ('Mountains, beach or a big city, and with which snacks?'),
  ('What would you teach me in one afternoon?'),
  ('What is something you want me to teach you?'),
  ('What do you think I am doing right now?'),
  ('Which outfit of mine is your favorite?'),
  ('What is the first thing you notice when we video call?'),
  ('What three things are always in your bag?'),
  ('What is the oldest thing you own and still love?'),
  ('What was the best part of last week?'),
  ('What is something you did today that you are glad about?'),
  ('What is something you would like to stop worrying about?'),
  ('What is one thing you never get tired of?'),
  ('What does a good hug fix for you?'),
  ('Which season feels most like us?'),
  ('What would you write on a postcard to me today?'),
  ('What would you ask the version of us ten years from now?'),
  ('What do you hope never changes about us?'),
  ('What is a promise you would like from me?'),
  ('What is a dream we should take seriously?'),
  ('What was your first impression of my voice?'),
  ('Which app would you delete from my phone?'),
  ('What is your guilty pleasure this month?'),
  ('What is the best thing you have eaten this week?'),
  ('What would we name a boat?'),
  ('If our pet could talk, what would it say about us?'),
  ('What game would you beat me at?'),
  ('What game would I beat you at?'),
  ('What is a book, film or show that changed your mood completely?'),
  ('What is the most romantic thing that is not romantic at all?'),
  ('What is one thing you want to remember about today?'),
  ('What makes you laugh even when you are angry with me?'),
  ('How did your family show love when you were small?'),
  ('What does home mean to you?'),
  ('What is a compliment you would like to hear more often?'),
  ('What is something about you that people get wrong?'),
  ('What is one thing you forgave yourself for?'),
  ('What would you do if we had a whole day with no phones?'),
  ('Which three words would you use for this week?'),
  ('Who in your life should I meet first?'),
  ('What is the best advice you would give a new couple?'),
  ('What do you want to celebrate next?'),
  ('What is a tiny luxury you love?'),
  ('What would your last text to me tonight say?'),
  ('What is one thing you want me to know before you sleep?')
on conflict (question_text) do nothing;

-- Every hour instead of once, so a missed midnight costs an hour, not a day.
-- It does nothing for couples who already have today's question.
select cron.schedule(
  'generate_daily_questions_job',
  '0 * * * *',
  $job$select public.generate_daily_questions();$job$
);

-- 4. Keeping it small ------------------------------------------------------

create or replace function public.tidy_notifications()
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_log where sent_at < now() - interval '30 days';
  -- Google drops a phone that was silent this long as well.
  delete from public.push_devices where seen_at < now() - interval '270 days';
  delete from cron.job_run_details where start_time < now() - interval '30 days';
$$;
revoke execute on function public.tidy_notifications()
  from public, anon, authenticated;

select cron.schedule(
  'tidy_notifications_job',
  '20 3 * * *',
  $job$select public.tidy_notifications();$job$
);
