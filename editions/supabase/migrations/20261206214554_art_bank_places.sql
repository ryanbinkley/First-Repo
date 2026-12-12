-- The art bank: where a photo may be used, and what it must never stand in for (the owner's notes on the
-- framing page, Dec. 6, 2026: a city's own police car only for that city's stories; a state trooper's car never
-- for a story about local police; a ferry photo not for rail or port stories).
alter table public.art_bank add column places text[] not null default '{}';  -- only for stories about these places; none: anywhere
alter table public.art_bank add column not_for text[] not null default '{}'; -- never for stories on these subjects
