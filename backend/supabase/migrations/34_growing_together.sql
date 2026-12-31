-- Times they met, a pet they raise together, special dates, usual hours, and
-- starred voice notes.
-- Only adds to what is there: no existing row is changed or removed. The one
-- policy it replaces (reading voice notes) shows starred ones as well.

-- 1. Starred voice notes ----------------------------------------------------
ALTER TABLE public.voice_drops
  ADD COLUMN IF NOT EXISTS kept_at timestamptz,
  ADD COLUMN IF NOT EXISTS kept_by uuid
    REFERENCES public.profiles(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS voice_drops_couple_created_idx
  ON public.voice_drops (couple_id, created_at DESC);
CREATE INDEX IF NOT EXISTS voice_drops_kept_by_idx
  ON public.voice_drops (kept_by) WHERE kept_by IS NOT NULL;

DROP POLICY IF EXISTS "Couple can read unexpired voice drops"
  ON public.voice_drops;
DROP POLICY IF EXISTS "Couple can read new and starred voice drops"
  ON public.voice_drops;
CREATE POLICY "Couple can read new and starred voice drops"
ON public.voice_drops FOR SELECT TO authenticated
USING (
  (expires_at > now() OR kept_at IS NOT NULL)
  AND public.is_member_of_couple(couple_id)
);

-- Only the star can change, never the recording.
REVOKE UPDATE, DELETE ON public.voice_drops FROM anon, authenticated;
GRANT UPDATE (kept_at, kept_by) ON public.voice_drops TO authenticated;
GRANT DELETE ON public.voice_drops TO authenticated;

DROP POLICY IF EXISTS "Star a voice note you were sent" ON public.voice_drops;
CREATE POLICY "Star a voice note you were sent"
ON public.voice_drops FOR UPDATE TO authenticated
USING (
  sender_id <> (SELECT auth.uid())
  AND public.is_member_of_couple(couple_id)
)
WITH CHECK (
  sender_id <> (SELECT auth.uid())
  AND public.is_member_of_couple(couple_id)
  AND (
    (kept_at IS NULL AND kept_by IS NULL)
    OR (kept_at IS NOT NULL AND kept_by = (SELECT auth.uid()))
  )
);

-- Taking the star off an old one lets it go for good.
DROP POLICY IF EXISTS "Let go of an old voice note you were sent" ON public.voice_drops;
CREATE POLICY "Let go of an old voice note you were sent"
ON public.voice_drops FOR DELETE TO authenticated
USING (
  sender_id <> (SELECT auth.uid())
  AND expires_at <= now()
  AND public.is_member_of_couple(couple_id)
);

-- 2. Still together, ask later ----------------------------------------------
-- The first day the app may ask how the visit was. Shared by both phones.
ALTER TABLE public.visits
  ADD COLUMN IF NOT EXISTS ask_after date;

-- 3. Times they met ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.meetings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  couple_id uuid NOT NULL REFERENCES public.couples(id) ON DELETE CASCADE,
  met_on date NOT NULL,
  last_day date NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (couple_id, met_on),
  CHECK (last_day BETWEEN met_on AND met_on + 366)
);

-- What each of them wants to remember. One each.
CREATE TABLE IF NOT EXISTS public.meeting_photos (
  meeting_id uuid NOT NULL REFERENCES public.meetings(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  storage_path text CHECK (char_length(storage_path) <= 200),
  words text CHECK (char_length(btrim(words)) BETWEEN 1 AND 140),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (meeting_id, user_id),
  CHECK (storage_path IS NOT NULL OR words IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS meeting_photos_user_idx
  ON public.meeting_photos (user_id);

ALTER TABLE public.meetings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.meeting_photos ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.meetings, public.meeting_photos FROM anon, authenticated;
GRANT SELECT ON public.meetings TO authenticated;
GRANT INSERT (couple_id, met_on, last_day) ON public.meetings TO authenticated;
GRANT SELECT ON public.meeting_photos TO authenticated;
GRANT INSERT (meeting_id, user_id, storage_path, words),
      UPDATE (meeting_id, user_id, storage_path, words)
  ON public.meeting_photos TO authenticated;

DROP POLICY IF EXISTS "Couple can read their meetings" ON public.meetings;
CREATE POLICY "Couple can read their meetings"
ON public.meetings FOR SELECT TO authenticated
USING (public.is_member_of_couple(couple_id));

DROP POLICY IF EXISTS "Couple can record a meeting" ON public.meetings;
CREATE POLICY "Couple can record a meeting"
ON public.meetings FOR INSERT TO authenticated
WITH CHECK (public.is_member_of_couple(couple_id));

DROP POLICY IF EXISTS "Couple can read their meeting photos" ON public.meeting_photos;
CREATE POLICY "Couple can read their meeting photos"
ON public.meeting_photos FOR SELECT TO authenticated
USING (EXISTS (
  SELECT 1 FROM public.meetings m
  WHERE m.id = meeting_id AND public.is_member_of_couple(m.couple_id)
));

-- The photo has to be in your own folder, or it could point at anything.
DROP POLICY IF EXISTS "Add your own meeting photo" ON public.meeting_photos;
CREATE POLICY "Add your own meeting photo"
ON public.meeting_photos FOR INSERT TO authenticated
WITH CHECK (
  user_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.meetings m
    WHERE m.id = meeting_id
      AND public.is_member_of_couple(m.couple_id)
      AND (storage_path IS NULL OR starts_with(
        storage_path, m.couple_id || '/' || (SELECT auth.uid()) || '/'))
  )
);

DROP POLICY IF EXISTS "Change your own meeting photo" ON public.meeting_photos;
CREATE POLICY "Change your own meeting photo"
ON public.meeting_photos FOR UPDATE TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (
  user_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.meetings m
    WHERE m.id = meeting_id
      AND public.is_member_of_couple(m.couple_id)
      AND (storage_path IS NULL OR starts_with(
        storage_path, m.couple_id || '/' || (SELECT auth.uid()) || '/'))
  )
);

-- 4. Usual hours ------------------------------------------------------------
-- When someone is awake, and when work or class keeps them busy. Existing
-- profile policies already let you change yours and your partner read it.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS day_hours jsonb;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_day_hours_shape;
ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_day_hours_shape
  CHECK (
    day_hours IS NULL
    OR (jsonb_typeof(day_hours) = 'object'
        AND octet_length(day_hours::text) <= 200)
  );

-- 5. Special dates ----------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.special_dates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  couple_id uuid NOT NULL REFERENCES public.couples(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('birthday', 'anniversary', 'other')),
  -- Whose birthday. Empty for everything else.
  person_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
  title text CHECK (char_length(btrim(title)) BETWEEN 1 AND 40),
  -- The first time it happened. It comes back every year.
  day date NOT NULL CHECK (day BETWEEN '1900-01-01' AND '2100-12-31'),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((kind = 'birthday') = (person_id IS NOT NULL)),
  CHECK (kind <> 'other' OR title IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS special_dates_couple_idx
  ON public.special_dates (couple_id);
CREATE INDEX IF NOT EXISTS special_dates_person_idx
  ON public.special_dates (person_id);
CREATE UNIQUE INDEX IF NOT EXISTS special_dates_one_birthday_each
  ON public.special_dates (couple_id, person_id) WHERE kind = 'birthday';

ALTER TABLE public.special_dates ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.special_dates FROM anon, authenticated;
GRANT SELECT, DELETE ON public.special_dates TO authenticated;
GRANT INSERT (couple_id, kind, person_id, title, day),
      UPDATE (title, day)
  ON public.special_dates TO authenticated;

DROP POLICY IF EXISTS "Couple can read their dates" ON public.special_dates;
CREATE POLICY "Couple can read their dates"
ON public.special_dates FOR SELECT TO authenticated
USING (public.is_member_of_couple(couple_id));

DROP POLICY IF EXISTS "Couple can add a date" ON public.special_dates;
CREATE POLICY "Couple can add a date"
ON public.special_dates FOR INSERT TO authenticated
WITH CHECK (
  public.is_member_of_couple(couple_id)
  AND (person_id IS NULL OR EXISTS (
    SELECT 1 FROM public.couples c
    WHERE c.id = couple_id AND person_id IN (c.bear_id, c.bunny_id)
  ))
);

DROP POLICY IF EXISTS "Couple can change a date" ON public.special_dates;
CREATE POLICY "Couple can change a date"
ON public.special_dates FOR UPDATE TO authenticated
USING (public.is_member_of_couple(couple_id))
WITH CHECK (public.is_member_of_couple(couple_id));

DROP POLICY IF EXISTS "Couple can remove a date" ON public.special_dates;
CREATE POLICY "Couple can remove a date"
ON public.special_dates FOR DELETE TO authenticated
USING (public.is_member_of_couple(couple_id));

-- 6. The pet ----------------------------------------------------------------
-- `pets` is taken by an older, unused table.
CREATE TABLE IF NOT EXISTS public.couple_pets (
  couple_id uuid PRIMARY KEY REFERENCES public.couples(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('dog', 'cat', 'tree')),
  name text NOT NULL CHECK (char_length(btrim(name)) BETWEEN 1 AND 16),
  adopted_on date NOT NULL DEFAULT ((now() AT TIME ZONE 'utc')::date),
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.couple_pets ENABLE ROW LEVEL SECURITY;

-- The day it came home is not theirs to set: its points count from there.
REVOKE ALL ON public.couple_pets FROM anon, authenticated;
GRANT SELECT ON public.couple_pets TO authenticated;
GRANT INSERT (couple_id, kind, name), UPDATE (kind, name)
  ON public.couple_pets TO authenticated;

DROP POLICY IF EXISTS "Couple can see their pet" ON public.couple_pets;
CREATE POLICY "Couple can see their pet"
ON public.couple_pets FOR SELECT TO authenticated
USING (public.is_member_of_couple(couple_id));

DROP POLICY IF EXISTS "Couple can bring a pet home" ON public.couple_pets;
CREATE POLICY "Couple can bring a pet home"
ON public.couple_pets FOR INSERT TO authenticated
WITH CHECK (public.is_member_of_couple(couple_id));

DROP POLICY IF EXISTS "Couple can rename or swap their pet" ON public.couple_pets;
CREATE POLICY "Couple can rename or swap their pet"
ON public.couple_pets FOR UPDATE TO authenticated
USING (public.is_member_of_couple(couple_id))
WITH CHECK (public.is_member_of_couple(couple_id));

CREATE INDEX IF NOT EXISTS love_drops_couple_created_idx
  ON public.love_drops (couple_id, created_at DESC);
CREATE INDEX IF NOT EXISTS connection_signals_couple_created_idx
  ON public.connection_signals (couple_id, created_at DESC);

-- How the caller's pet is doing. Nothing is stored: it is worked out from what
-- both of them did each day since it came home, so both phones always agree.
--
-- Every day has a bowl of 12. Each kind of thing counts once per person per
-- day, and once more when both did it, so ten kisses feed no more than one.
-- A day uses up 4. Days they are together in person use up nothing.
--
-- SECURITY DEFINER because a partner's answer and photo stay hidden from the
-- caller until their own is in. It takes no arguments, only ever looks at the
-- caller's own couple, and tells no more than who did what kind of thing today,
-- which the app already shows.
CREATE OR REPLACE FUNCTION public.couple_pet()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  steps CONSTANT int[] := ARRAY[0, 20, 60, 120, 200];
  most CONSTANT int := 240;
  bowl_size CONSTANT int := 12;
  uses CONSTANT int := 4;
  -- How far below a stage it can slip before it goes back one.
  slack CONSTANT int := 8;
  worth CONSTANT jsonb := '{"question": 2, "photo": 2, "outfit": 1,
                            "love": 1, "voice": 1, "sleep": 1}';
  me uuid := (SELECT auth.uid());
  partner uuid;
  couple public.couples%ROWTYPE;
  pet public.couple_pets%ROWTYPE;
  today date := (now() AT TIME ZONE 'utc')::date;
  since timestamptz;
  points int := 10;
  stage int := 1;
  best int := 1;
  quiet int := 0;
  one record;
  done_today jsonb := '{}';
  bowl_today int := 0;
  together_today boolean := false;
BEGIN
  IF me IS NULL THEN
    RETURN NULL;
  END IF;
  SELECT * INTO couple FROM public.couples c
  WHERE c.bear_id = me OR c.bunny_id = me
  LIMIT 1;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  SELECT * INTO pet FROM public.couple_pets p WHERE p.couple_id = couple.id;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  partner := CASE WHEN couple.bear_id = me
    THEN couple.bunny_id ELSE couple.bear_id END;
  since := pet.adopted_on::timestamp AT TIME ZONE 'utc';

  FOR one IN
    WITH did AS (
      SELECT q.date AS day, 'question' AS what, a.user_id AS who
      FROM public.daily_connections q
      JOIN public.daily_answers a ON a.daily_connection_id = q.id
      WHERE q.couple_id = couple.id
        AND q.date BETWEEN pet.adopted_on AND today
      UNION ALL
      SELECT d.date, 'photo', d.user_id FROM public.daily_photos d
      WHERE d.couple_id = couple.id
        AND d.date BETWEEN pet.adopted_on AND today
      UNION ALL
      SELECT d.date, 'outfit', d.user_id FROM public.daily_outfits d
      WHERE d.couple_id = couple.id
        AND d.date BETWEEN pet.adopted_on AND today
      UNION ALL
      SELECT (l.created_at AT TIME ZONE 'utc')::date, 'love', l.sender_id
      FROM public.love_drops l
      WHERE l.couple_id = couple.id AND l.created_at >= since
      UNION ALL
      SELECT (v.created_at AT TIME ZONE 'utc')::date, 'voice', v.sender_id
      FROM public.voice_drops v
      WHERE v.couple_id = couple.id AND v.created_at >= since
      UNION ALL
      SELECT (s.created_at AT TIME ZONE 'utc')::date, 'sleep', s.user_id
      FROM public.connection_signals s
      WHERE s.couple_id = couple.id AND s.created_at >= since
        AND s.signal_type IN ('goodNight', 'goodMorning')
    ),
    kinds AS (
      SELECT did.day, did.what,
        bool_or(did.who = me) AS mine,
        coalesce(bool_or(did.who = partner), false) AS theirs
      FROM did
      WHERE did.who IN (me, partner)
      GROUP BY did.day, did.what
    ),
    bowls AS (
      SELECT kinds.day,
        least(bowl_size, sum((worth ->> kinds.what)::int * (
          kinds.mine::int + kinds.theirs::int
          + (kinds.mine AND kinds.theirs)::int)))::int AS bowl,
        jsonb_object_agg(kinds.what, jsonb_build_object(
          'mine', kinds.mine, 'theirs', kinds.theirs)) AS what
      FROM kinds
      GROUP BY kinds.day
    )
    SELECT days.day::date AS day,
      coalesce(bowls.bowl, 0) AS bowl,
      coalesce(bowls.what, '{}'::jsonb) AS what,
      EXISTS (
        SELECT 1 FROM public.visits v
        WHERE v.couple_id = couple.id
          AND days.day::date BETWEEN v.visit_date
            AND greatest(v.visit_date, v.ask_after - 1)
      ) OR EXISTS (
        SELECT 1 FROM public.meetings m
        WHERE m.couple_id = couple.id
          AND days.day::date BETWEEN m.met_on AND m.last_day
      ) AS together
    FROM generate_series(
      pet.adopted_on::timestamp, today::timestamp, interval '1 day') AS days(day)
    LEFT JOIN bowls ON bowls.day = days.day::date
    ORDER BY days.day
  LOOP
    points := points + one.bowl;
    IF one.bowl > 0 OR one.together THEN
      quiet := 0;
    ELSIF one.day < today THEN
      quiet := quiet + 1;
    END IF;
    -- The day it arrived is free, and today is not over yet.
    IF one.day < today AND one.day > pet.adopted_on AND NOT one.together THEN
      points := points - uses;
    END IF;
    points := least(most, greatest(0, points));
    WHILE stage < 5 AND points >= steps[stage + 1] LOOP
      stage := stage + 1;
    END LOOP;
    WHILE stage > 1 AND points < steps[stage] - slack LOOP
      stage := stage - 1;
    END LOOP;
    best := greatest(best, stage);
    -- The last row is today.
    done_today := one.what;
    bowl_today := one.bowl;
    together_today := one.together;
  END LOOP;

  RETURN jsonb_build_object(
    'kind', pet.kind,
    'name', pet.name,
    'adopted_on', pet.adopted_on,
    'stage', stage,
    'best', best,
    'points', points,
    'from', steps[stage],
    'to', CASE WHEN stage < 5 THEN steps[stage + 1] ELSE most END,
    'bowl', bowl_today,
    'bowl_size', bowl_size,
    'uses', uses,
    'quiet', quiet,
    'together', together_today,
    'today', done_today,
    'worth', worth
  );
END;
$$;

REVOKE ALL ON FUNCTION public.couple_pet() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.couple_pet() TO authenticated;
