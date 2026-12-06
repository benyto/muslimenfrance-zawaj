-- Include both directions in the total; unread is incoming-only. Preserve the
-- caller-only scope, ignored-profile filtering and private-photo rules.
-- PostgreSQL requires replacing the function when its return type changes.
begin;
drop function public.get_my_conversations();

create function public.get_my_conversations()
returns table (
  conversation_id uuid,
  other_profile_id uuid,
  other_nickname text,
  other_photo_key text,
  other_last_seen_at timestamptz,
  last_message_at timestamptz,
  last_message_content text,
  last_message_sender_profile_id uuid,
  unread_count bigint,
  message_count bigint
)
language plpgsql
security definer
set search_path = public
stable
as $$
declare
  v_caller_profile_id uuid;
  v_caller_shares boolean;
begin
  select p.id, p.show_online_status into v_caller_profile_id, v_caller_shares
  from public.profiles p where p.user_id = auth.uid();
  if v_caller_profile_id is null then
    return;
  end if;

  return query
  select
    c.id,
    op.id,
    op.nickname::text,
    (
      select pp.storage_key
      from public.profile_photos pp
      where pp.profile_id = op.id
        and pp.moderation_status = 'approved'
        and (pp.visibility = 'public' or public.can_view_private_photos(v_caller_profile_id, op.id))
      order by pp.position
      limit 1
    ),
    case when v_caller_shares and op.show_online_status then op.last_seen_at else null end,
    c.last_message_at,
    c.last_message_content,
    c.last_message_sender_profile_id,
    stats.unread_count,
    stats.message_count
  from public.conversations c
  join public.profiles op
    on op.id = case when c.profile1_id = v_caller_profile_id then c.profile2_id else c.profile1_id end
  cross join lateral (
    select count(*) as message_count,
      count(*) filter (where m.recipient_profile_id = v_caller_profile_id and not m.is_read) as unread_count
    from public.messages m
    where m.conversation_id = c.id
  ) stats
  where (c.profile1_id = v_caller_profile_id or c.profile2_id = v_caller_profile_id)
    and not public.is_profile_ignored(v_caller_profile_id, op.id)
  order by c.last_message_at desc;
end;
$$;

revoke execute on function public.get_my_conversations() from anon, authenticated, public;
grant execute on function public.get_my_conversations() to authenticated;
commit;
