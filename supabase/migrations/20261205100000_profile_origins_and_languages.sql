begin;

-- Multiple origins and a shared language vocabulary. Deploy before the new web build.
-- Retain/synchronize the scalar origin for older open web sessions and old RPC callers.
alter table public.profiles add column origin_country_codes text[] not null default '{}';
-- Backfill must not make every member appear newly edited in discovery.
alter table public.profiles disable trigger trg_profiles_updated_at;
update public.profiles set origin_country_codes = array[upper(origin_country_code)] where origin_country_code is not null;

create function public.normalize_profile_language(p_value text)
returns text language sql immutable set search_path = public as $$
  select case lower(translate(btrim(p_value), 'àâäáãåéèêëíìîïóòôöõúùûüçñ', 'aaaaaaeeeeiiiiooooouuuucn'))
    when 'fr' then 'fr'
    when 'francais' then 'fr'
    when 'french' then 'fr'
    when 'ar' then 'ar'
    when 'arabe' then 'ar'
    when 'arabic' then 'ar'
    when 'en' then 'en'
    when 'anglais' then 'en'
    when 'english' then 'en'
    when 'ber' then 'ber'
    when 'amazigh (berbere)' then 'ber'
    when 'amazigh' then 'ber'
    when 'berbere' then 'ber'
    when 'tamazight' then 'ber'
    when 'berber' then 'ber'
    when 'kab' then 'kab'
    when 'kabyle' then 'kab'
    when 'rif' then 'rif'
    when 'rifain (tarifit)' then 'rif'
    when 'rifain' then 'rif'
    when 'tarifit' then 'rif'
    when 'shi' then 'shi'
    when 'chleuh (tachelhit)' then 'shi'
    when 'chleuh' then 'shi'
    when 'tachelhit' then 'shi'
    when 'ary' then 'ary'
    when 'arabe marocain (darija)' then 'ary'
    when 'darija' then 'ary'
    when 'arabe marocain' then 'ary'
    when 'de' then 'de'
    when 'allemand' then 'de'
    when 'german' then 'de'
    when 'es' then 'es'
    when 'espagnol' then 'es'
    when 'spanish' then 'es'
    when 'it' then 'it'
    when 'italien' then 'it'
    when 'italian' then 'it'
    when 'pt' then 'pt'
    when 'portugais' then 'pt'
    when 'portuguese' then 'pt'
    when 'tr' then 'tr'
    when 'turc' then 'tr'
    when 'turkish' then 'tr'
    when 'nl' then 'nl'
    when 'neerlandais' then 'nl'
    when 'dutch' then 'nl'
    when 'ur' then 'ur'
    when 'ourdou' then 'ur'
    when 'urdu' then 'ur'
    when 'fa' then 'fa'
    when 'persan (farsi)' then 'fa'
    when 'persan' then 'fa'
    when 'farsi' then 'fa'
    when 'persian' then 'fa'
    when 'ps' then 'ps'
    when 'pachto' then 'ps'
    when 'pashto' then 'ps'
    when 'ku' then 'ku'
    when 'kurde' then 'ku'
    when 'kurdish' then 'ku'
    when 'bn' then 'bn'
    when 'bengali' then 'bn'
    when 'bangla' then 'bn'
    when 'hi' then 'hi'
    when 'hindi' then 'hi'
    when 'pa' then 'pa'
    when 'pendjabi' then 'pa'
    when 'punjabi' then 'pa'
    when 'panjabi' then 'pa'
    when 'ta' then 'ta'
    when 'tamoul' then 'ta'
    when 'tamil' then 'ta'
    when 'so' then 'so'
    when 'somali' then 'so'
    when 'wo' then 'wo'
    when 'wolof' then 'wo'
    when 'ff' then 'ff'
    when 'peul' then 'ff'
    when 'fulani' then 'ff'
    when 'fulfulde' then 'ff'
    when 'pulaar' then 'ff'
    when 'bm' then 'bm'
    when 'bambara' then 'bm'
    when 'snk' then 'snk'
    when 'soninke' then 'snk'
    when 'ha' then 'ha'
    when 'haoussa' then 'ha'
    when 'hausa' then 'ha'
    when 'sw' then 'sw'
    when 'swahili' then 'sw'
    when 'ln' then 'ln'
    when 'lingala' then 'ln'
    when 'am' then 'am'
    when 'amharique' then 'am'
    when 'amharic' then 'am'
    when 'ti' then 'ti'
    when 'tigrigna' then 'ti'
    when 'tigrinya' then 'ti'
    when 'id' then 'id'
    when 'indonesien' then 'id'
    when 'indonesian' then 'id'
    when 'ms' then 'ms'
    when 'malais' then 'ms'
    when 'malay' then 'ms'
    when 'sq' then 'sq'
    when 'albanais' then 'sq'
    when 'albanian' then 'sq'
    when 'bs' then 'bs'
    when 'bosnien' then 'bs'
    when 'bosnian' then 'bs'
    when 'ru' then 'ru'
    when 'russe' then 'ru'
    when 'russian' then 'ru'
    when 'uk' then 'uk'
    when 'ukrainien' then 'uk'
    when 'ukrainian' then 'uk'
    when 'pl' then 'pl'
    when 'polonais' then 'pl'
    when 'polish' then 'pl'
    when 'ro' then 'ro'
    when 'roumain' then 'ro'
    when 'romanian' then 'ro'
    when 'el' then 'el'
    when 'grec' then 'el'
    when 'greek' then 'el'
    when 'zh' then 'zh'
    when 'chinois (mandarin)' then 'zh'
    when 'chinois' then 'zh'
    when 'mandarin' then 'zh'
    when 'chinese' then 'zh'
    when 'ja' then 'ja'
    when 'japonais' then 'ja'
    when 'japanese' then 'ja'
    when 'ko' then 'ko'
    when 'coreen' then 'ko'
    when 'korean' then 'ko'
    when 'vi' then 'vi'
    when 'vietnamien' then 'vi'
    when 'vietnamese' then 'vi'
    when 'th' then 'th'
    when 'thai' then 'th'
    when 'sv' then 'sv'
    when 'suedois' then 'sv'
    when 'swedish' then 'sv'
    when 'da' then 'da'
    when 'danois' then 'da'
    when 'danish' then 'da'
    when 'no' then 'no'
    when 'norvegien' then 'no'
    when 'norwegian' then 'no'
    when 'fi' then 'fi'
    when 'finnois' then 'fi'
    when 'finnish' then 'fi'
    when 'he' then 'he'
    when 'hebreu' then 'he'
    when 'hebrew' then 'he'
    when 'ht' then 'ht'
    when 'creole haitien' then 'ht'
    when 'haitian creole' then 'ht'
    when 'fsl' then 'fsl'
    when 'langue des signes francaise' then 'fsl'
    when 'lsf' then 'fsl'
    else btrim(p_value) end;
$$;
revoke all on function public.normalize_profile_language(text) from public, anon;
grant execute on function public.normalize_profile_language(text) to authenticated, service_role;

-- Normalize known historic names/codes; never discard an unrecognized language.
update public.profiles p set languages_spoken = coalesce((
  select array_agg(value order by first_position) from (
    select public.normalize_profile_language(value) as value, min(position) as first_position
    from unnest(p.languages_spoken) with ordinality as original(value, position)
    where btrim(value) <> '' group by public.normalize_profile_language(value)
  ) normalized
), '{}');

alter table public.profiles enable trigger trg_profiles_updated_at;

create function public.normalize_profile_culture()
returns trigger language plpgsql set search_path = public as $$
declare
  v_existing_languages text[] := '{}';
begin
  -- BEFORE INSERT also runs for INSERT ... ON CONFLICT UPDATE. Existing
  -- owners must be able to save a profile that still contains a legacy value.
  if tg_op = 'UPDATE' then
    v_existing_languages := old.languages_spoken;
  elsif current_user = 'authenticated' and new.user_id = auth.uid() then
    select p.languages_spoken into v_existing_languages
    from public.profiles p where p.user_id = auth.uid();
    v_existing_languages := coalesce(v_existing_languages, '{}');
  end if;
  if tg_op = 'INSERT' then
    if cardinality(new.origin_country_codes) = 0 and new.origin_country_code is not null then
      new.origin_country_codes := array[new.origin_country_code];
    end if;
  elsif new.origin_country_code is distinct from old.origin_country_code
    and new.origin_country_codes is not distinct from old.origin_country_codes then
    new.origin_country_codes := case when new.origin_country_code is null then '{}'::text[] else array[new.origin_country_code] end;
  end if;
  select coalesce(array_agg(value order by first_position), '{}') into new.origin_country_codes
  from (
    select upper(btrim(value)) as value, min(position) as first_position
    from unnest(new.origin_country_codes) with ordinality as original(value, position)
    group by upper(btrim(value))
  ) normalized;
  if cardinality(new.origin_country_codes) > 10 or exists (
    select 1 from unnest(new.origin_country_codes) value where value is null or value !~ '^[A-Z]{2}$'
  ) then raise exception 'INVALID_ORIGIN_COUNTRIES' using errcode = '23514'; end if;
  new.origin_country_code := new.origin_country_codes[1];

  select coalesce(array_agg(value order by first_position), '{}') into new.languages_spoken
  from (
    select public.normalize_profile_language(value) as value, min(position) as first_position
    from unnest(new.languages_spoken) with ordinality as original(value, position)
    where btrim(value) <> '' group by public.normalize_profile_language(value)
  ) normalized;
  -- Owners may keep/remove legacy values, but new choices must come from the catalog.
  if current_user = 'authenticated' then
    if cardinality(new.languages_spoken) > 10 then
      raise exception 'TOO_MANY_LANGUAGES' using errcode = '23514';
    end if;
    if exists (
      select 1 from unnest(new.languages_spoken) value
      where value <> all (array['fr','ar','en','ber','kab','rif','shi','ary','de','es','it','pt','tr','nl','ur','fa','ps','ku','bn','hi','pa','ta','so','wo','ff','bm','snk','ha','sw','ln','am','ti','id','ms','sq','bs','ru','uk','pl','ro','el','zh','ja','ko','vi','th','sv','da','no','fi','he','ht','fsl']::text[])
        and not (value = any(v_existing_languages))
    ) then raise exception 'UNKNOWN_LANGUAGE' using errcode = '23514'; end if;
  end if;
  return new;
end;
$$;
revoke all on function public.normalize_profile_culture() from public, anon, authenticated;
create trigger trg_profiles_normalize_culture before insert or update on public.profiles
for each row execute function public.normalize_profile_culture();
create index profiles_origin_country_codes_idx on public.profiles using gin(origin_country_codes);
create index profiles_languages_spoken_idx on public.profiles using gin(languages_spoken);

drop function public.search_profiles(text, text, text, text, text, text, int, int, int, int);

create function public.search_profiles(
  p_gender text default null,
  p_commune_insee_code text default null,
  p_department_code text default null,
  p_region_code text default null,
  p_relationship_goal text default null,
  p_origin_country_code text default null,
  p_min_age int default null,
  p_max_age int default null,
  p_limit int default 24,
  p_offset int default 0,
  p_origin_country_codes text[] default null,
  p_languages_spoken text[] default null
)
returns table (
  id uuid,
  nickname text,
  gender text,
  age int,
  commune_insee_code text,
  commune_nom text,
  relationship_goal text,
  religion text,
  primary_photo_key text
)
language plpgsql
security definer
set search_path = public
stable
as $$
declare
  v_caller_profile_id uuid;
begin
  select p.id into v_caller_profile_id
  from public.profiles p
  where p.user_id = auth.uid() and p.moderation_status = 'approved' and p.deleted_at is null;

  if v_caller_profile_id is null then
    raise exception 'PROFILE_NOT_APPROVED' using errcode = '42501';
  end if;

  if p_limit is null or p_limit > 48 then
    p_limit := 48;
  end if;
  if p_limit < 1 then
    p_limit := 1;
  end if;
  if p_offset is null or p_offset < 0 then
    p_offset := 0;
  end if;

  return query
  select
    p.id,
    p.nickname::text,
    p.gender::text,
    date_part('year', age(p.birthdate))::int as age,
    p.commune_insee_code,
    cf.nom_standard::text,
    p.relationship_goal::text,
    p.religion::text,
    ph.storage_key as primary_photo_key
  from public.profiles p
  left join public.communes_fr cf on cf.code_insee = p.commune_insee_code
  left join lateral (
    select pp.storage_key
    from public.profile_photos pp
    where pp.profile_id = p.id
      and pp.moderation_status = 'approved'
      and (pp.visibility = 'public' or public.can_view_private_photos(v_caller_profile_id, p.id))
    order by pp.position
    limit 1
  ) ph on true
  where p.moderation_status = 'approved'
    and p.deleted_at is null
    and p.id <> v_caller_profile_id
    and not public.is_profile_ignored(v_caller_profile_id, p.id)
    and (p_gender is null or p.gender = p_gender)
    and (p_commune_insee_code is null or p.commune_insee_code = p_commune_insee_code)
    and (p_department_code is null or cf.dep_code = p_department_code)
    and (p_region_code is null or cf.reg_code = p_region_code)
    and (p_relationship_goal is null or p.relationship_goal = p_relationship_goal)
    and (p_origin_country_code is null or upper(p_origin_country_code) = any(p.origin_country_codes))
    and (coalesce(cardinality(p_origin_country_codes), 0) = 0 or p.origin_country_codes && p_origin_country_codes)
    and (coalesce(cardinality(p_languages_spoken), 0) = 0 or p.languages_spoken && p_languages_spoken)
    and (p_min_age is null or date_part('year', age(p.birthdate)) >= p_min_age)
    and (p_max_age is null or date_part('year', age(p.birthdate)) <= p_max_age)
  order by p.updated_at desc, p.id
  limit p_limit offset p_offset;
end;
$$;

revoke execute on function public.search_profiles(text, text, text, text, text, text, int, int, int, int, text[], text[]) from anon, authenticated, public;
grant execute on function public.search_profiles(text, text, text, text, text, text, int, int, int, int, text[], text[]) to authenticated;

drop function public.get_profile_detail(uuid);
create function public.get_profile_detail(p_profile_id uuid)
returns table (
  id uuid,
  nickname text,
  gender text,
  age int,
  commune_insee_code text,
  commune_nom text,
  department_name text,
  region_name text,
  origin_country_code text,
  bio text,
  looking_for text,
  last_seen_at timestamptz,
  interests text[],
  height int,
  weight int,
  eye_color text,
  hair_color text,
  body_type text,
  education_level text,
  occupation text,
  employment_status text,
  income_range text,
  ethnicity text,
  religion text,
  religiosity_level text,
  languages_spoken text[],
  relationship_goal text,
  smoker text,
  drinker text,
  has_children boolean,
  wants_children text,
  photo_keys text[],
  private_photo_count int,
  photo_access_status text,
  origin_country_codes text[]
)
language plpgsql
security definer
set search_path = public
stable
as $$
declare
  v_caller_profile_id uuid;
  v_caller_shares boolean;
  v_can_view boolean;
  v_access_status text;
begin
  select p.id, p.show_online_status into v_caller_profile_id, v_caller_shares
  from public.profiles p
  where p.user_id = auth.uid() and p.moderation_status = 'approved' and p.deleted_at is null;

  if v_caller_profile_id is null then
    raise exception 'PROFILE_NOT_APPROVED' using errcode = '42501';
  end if;

  v_can_view := public.can_view_private_photos(v_caller_profile_id, p_profile_id);

  select case when pa.status = 'granted' then 'granted' else 'pending' end
  into v_access_status
  from public.photo_access pa
  where pa.owner_profile_id = p_profile_id and pa.viewer_profile_id = v_caller_profile_id;
  v_access_status := coalesce(v_access_status, 'none');

  return query
  select
    p.id, p.nickname::text, p.gender::text,
    date_part('year', age(p.birthdate))::int as age,
    p.commune_insee_code, cf.nom_standard::text, dep.name::text, reg.name::text,
    p.origin_country_code::text,
    p.bio, p.looking_for,
    case when v_caller_shares and p.show_online_status then p.last_seen_at else null end,
    p.interests, p.height, p.weight, p.eye_color::text, p.hair_color::text, p.body_type::text,
    p.education_level::text, p.occupation::text, p.employment_status::text, p.income_range::text,
    -- Ethnicity is only shown once the member has consented to wording that
    -- covers it (see the comment at the top of this migration).
    case when p.special_category_consent_version >= '2026-11-15' then p.ethnicity::text else null end,
    p.religion::text, p.religiosity_level::text, p.languages_spoken,
    p.relationship_goal::text, p.smoker::text, p.drinker::text, p.has_children, p.wants_children::text,
    coalesce(
      (select array_agg(pp.storage_key order by pp.position)
       from public.profile_photos pp
       where pp.profile_id = p.id
         and pp.moderation_status = 'approved'
         and (pp.visibility = 'public' or v_can_view)),
      '{}'
    ) as photo_keys,
    (
      select count(*)::int
      from public.profile_photos pp
      where pp.profile_id = p.id
        and pp.moderation_status = 'approved'
        and pp.visibility = 'private'
        and not v_can_view
    ) as private_photo_count,
    v_access_status,
    p.origin_country_codes
  from public.profiles p
  left join public.communes_fr cf on cf.code_insee = p.commune_insee_code
  left join public.departments dep on dep.code = cf.dep_code
  left join public.regions reg on reg.code = cf.reg_code
  where p.id = p_profile_id and p.moderation_status = 'approved' and p.deleted_at is null;

  if not found then
    raise exception 'PROFILE_NOT_FOUND' using errcode = 'P0002';
  end if;
end;
$$;

revoke execute on function public.get_profile_detail(uuid) from public, anon, authenticated;
grant execute on function public.get_profile_detail(uuid) to authenticated;

commit;
