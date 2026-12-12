-- Scenery for the end of an edition (the owner, Dec. 10, 2026, of the end-card photos: "I think they could all
-- work. Rotate through them. We could also use any other non-specific epic scenery shots"; "For the morning
-- edition, we can use shots that evoke mid-day, or morning. And afternoon evening shots for the late edition").
-- They're art bank rows with use 'scenery' and their light; the phone reads the approved ones and shows a
-- different one each day (EditionsCore's Scenery). The rows are loaded from outside this repo, as the art bank's
-- other photos are.
alter table public.art_bank drop constraint art_bank_use_check;
alter table public.art_bank add constraint art_bank_use_check check (use in ('news', 'letters', 'both', 'scenery'));
alter table public.art_bank add column light text check (light in ('morning', 'evening'));
alter table public.art_bank add constraint art_bank_scenery_light check ((use = 'scenery') = (light is not null));
comment on column public.art_bank.light is 'Scenery only: morning (morning and midday, for the Early Edition) or evening (afternoon and evening, for the Late Edition).';
