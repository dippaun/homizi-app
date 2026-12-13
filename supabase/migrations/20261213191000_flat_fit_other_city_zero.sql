-- HOM-92 (2/2): flat_fit gives 0% to a home in another city than the
-- viewer's search city, so every list uses the same rule: everyone is shown,
-- another city or nothing comparable is 0%.
begin;

create or replace function public.flat_fit(p_listing_ids uuid[])
 returns table(listing_id uuid, score integer, band text, estimated boolean, misses_must boolean, factors jsonb)
 language sql
 stable security definer
 set search_path to ''
as $function$
  -- HOM-92: a home in another city than my search city scores 0% (nothing
  -- comparable); a missing score is 0. The engine itself is unchanged.
  with me as (
    select lower(split_part(btrim(coalesce(nullif(btrim(t.search_city), ''), nullif(btrim(ai.current_city), ''), '')), ',', 1)) as city
      from (select auth.uid() as u) x
      left join public.role_tenant t on t.user_id = x.u
      left join public.account_identity ai on ai.user_id = x.u
  )
  select f.listing_id,
         case when other_city then 0 else coalesce(f.score, 0) end,
         case when other_city or f.score is null then 'low' else f.band end,
         case when other_city then false else f.estimated end,
         case when other_city then false else f.misses_must end,
         f.factors
    from private.flat_fit_as(auth.uid(), p_listing_ids) f
    left join public.properties p on p.id = f.listing_id
    cross join me
    cross join lateral (select (me.city <> '' and coalesce(btrim(p.city), '') <> ''
                                and lower(split_part(btrim(p.city), ',', 1)) <> me.city) as other_city) oc;
$function$;

commit;
