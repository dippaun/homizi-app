-- A person can never like or pass their own profile.
-- Only blocks new rows. It does not change or delete any existing row.
-- NOT applied to hosted staging by this PR: Deep approves that separately.

create or replace function public.block_self_interest()
returns trigger
language plpgsql
set search_path = ''
as $f$
begin
  if new.target_type::text = 'user'
     and new.target_id::text = new.actor_user_id::text then
    raise exception 'You cannot like or pass your own profile.'
      using errcode = '22023';
  end if;
  return new;
end
$f$;

drop trigger if exists block_self_interest on public.interests;
create trigger block_self_interest
  before insert on public.interests
  for each row execute function public.block_self_interest();
