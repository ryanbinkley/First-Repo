-- Bank photos tied to a place (the owner, Dec. 6, 2026): "any vehicles (or uniforms, or signs or any other generic
-- photos with specific markings) can't be used for stories about different locales." `places` (added earlier)
-- says where a photo may be used; these say why, and what a story must name to use it.
alter table public.art_bank add column markings text not null default '';
alter table public.art_bank add column must_mention text[] not null default '{}';
comment on column public.art_bank.places is 'Where the photo may be used: only stories about one of these places (its markings or landmarks tie it to them). Empty: any Alaska story.';
comment on column public.art_bank.markings is 'What in the photo ties it to a place or an organization: a name on a vehicle, uniform or sign, or a landmark.';
comment on column public.art_bank.must_mention is 'A story must name one of these to use the photo (a hospital, campus or port shown by name). Empty: none needed.';
comment on column public.art_bank.not_for is 'Subjects the photo must never stand in for.';
