-- Story IDs are the stories' adn.com links, which often run past 80 characters (up to about 140). A batch
-- with one such row was refused whole, so phones sent their editions but never the stories in them or any
-- event (Dec. 8, 2026). The phones keep what they couldn't send, so it all arrives once this is applied.
alter table public.events drop constraint events_story_id_check;
alter table public.events add constraint events_story_id_check check (length(story_id) <= 400);
alter table public.edition_stories drop constraint edition_stories_story_id_check;
alter table public.edition_stories add constraint edition_stories_story_id_check check (length(story_id) <= 400);
