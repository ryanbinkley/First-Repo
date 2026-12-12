-- Bank photos tied to a place also serve statewide stories (the owner, Dec. 7, 2026): "statewide stories could use
-- Anchorage specific imagery, that's ok, as long as the story has a statewide focus that could include anchorage.
-- It's stories that are specific to a region, that need a more generic photo, or one that matches that region." A
-- photo naming a hospital or a campus serves its whole subject ("UAA photos could be used for any UA story, unless
-- it's specific to a campus"), so a story no longer has to name it; it only mustn't be about another one.
alter table public.art_bank rename column must_mention to not_if_named;
comment on column public.art_bank.places is 'Where the photo is from (its markings or landmarks tie it there): used on stories about one of these places and on statewide stories, never on a story about another place. Empty: any Alaska story.';
comment on column public.art_bank.not_if_named is 'Not used on a story about one of these (another hospital or campus than the one the photo names), matched as whole words. Empty: none.';
