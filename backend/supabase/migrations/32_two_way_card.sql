-- The two-way card: how each person is drawn, promise cards, and the next visit.
-- Nothing here changes or removes existing data.

-- 1. Figures ---------------------------------------------------------------
-- Existing profile policies already let you update your own row and let your
-- partner read it.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS figure jsonb;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_figure_shape;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_figure_shape
  CHECK (
    figure IS NULL
    OR (jsonb_typeof(figure) = 'object' AND octet_length(figure::text) <= 1000)
  );

-- 2. Promise cards ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.promises (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  couple_id uuid NOT NULL REFERENCES public.couples(id) ON DELETE CASCADE,
  giver_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  body text NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 80),
  created_at timestamptz NOT NULL DEFAULT now(),
  used_at timestamptz
);

CREATE INDEX IF NOT EXISTS promises_couple_created_idx
  ON public.promises (couple_id, created_at DESC);
CREATE INDEX IF NOT EXISTS promises_giver_idx
  ON public.promises (giver_id);

ALTER TABLE public.promises ENABLE ROW LEVEL SECURITY;

-- Column grants, not just policies: once given, the words cannot be edited.
REVOKE ALL ON public.promises FROM anon, authenticated;
GRANT SELECT, DELETE ON public.promises TO authenticated;
GRANT INSERT (couple_id, giver_id, body) ON public.promises TO authenticated;
GRANT UPDATE (used_at) ON public.promises TO authenticated;

CREATE POLICY "Couple can read promises"
ON public.promises FOR SELECT TO authenticated
USING (public.is_member_of_couple(couple_id));

CREATE POLICY "Give a promise as yourself"
ON public.promises FOR INSERT TO authenticated
WITH CHECK (
  giver_id = (SELECT auth.uid())
  AND public.is_member_of_couple(couple_id)
);

-- Only the person holding a promise can use it, and only once.
CREATE POLICY "Holder can use a promise"
ON public.promises FOR UPDATE TO authenticated
USING (
  giver_id <> (SELECT auth.uid())
  AND used_at IS NULL
  AND public.is_member_of_couple(couple_id)
)
WITH CHECK (
  giver_id <> (SELECT auth.uid())
  AND used_at IS NOT NULL
  AND public.is_member_of_couple(couple_id)
);

CREATE POLICY "Giver can take back an unused promise"
ON public.promises FOR DELETE TO authenticated
USING (
  giver_id = (SELECT auth.uid())
  AND used_at IS NULL
  AND public.is_member_of_couple(couple_id)
);

-- 3. Next visit ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.visits (
  couple_id uuid PRIMARY KEY REFERENCES public.couples(id) ON DELETE CASCADE,
  visit_date date NOT NULL,
  updated_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS visits_updated_by_idx ON public.visits (updated_by);

ALTER TABLE public.visits ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.visits FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.visits TO authenticated;

CREATE POLICY "Couple can read their visit"
ON public.visits FOR SELECT TO authenticated
USING (public.is_member_of_couple(couple_id));

CREATE POLICY "Couple can plan a visit"
ON public.visits FOR INSERT TO authenticated
WITH CHECK (
  updated_by = (SELECT auth.uid())
  AND public.is_member_of_couple(couple_id)
);

CREATE POLICY "Couple can move a visit"
ON public.visits FOR UPDATE TO authenticated
USING (public.is_member_of_couple(couple_id))
WITH CHECK (
  updated_by = (SELECT auth.uid())
  AND public.is_member_of_couple(couple_id)
);

CREATE POLICY "Couple can clear a visit"
ON public.visits FOR DELETE TO authenticated
USING (public.is_member_of_couple(couple_id));
