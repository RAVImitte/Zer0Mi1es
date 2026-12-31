-- What kind of clothes, not only their colours, so a hoodie looks like one.
-- Nothing here changes or removes existing data: older outfits stay null and
-- the app draws them as a T-shirt and jeans.
ALTER TABLE public.daily_outfits
  ADD COLUMN IF NOT EXISTS top_kind text,
  ADD COLUMN IF NOT EXISTS bottom_kind text;

-- A short word, not a fixed list, so new clothes need no database change.
ALTER TABLE public.daily_outfits
  DROP CONSTRAINT IF EXISTS daily_outfits_kind_shape;

ALTER TABLE public.daily_outfits
  ADD CONSTRAINT daily_outfits_kind_shape
  CHECK (
    (top_kind IS NULL OR top_kind ~ '^[A-Za-z]{1,20}$')
    AND (bottom_kind IS NULL OR bottom_kind ~ '^[A-Za-z]{1,20}$')
  );
