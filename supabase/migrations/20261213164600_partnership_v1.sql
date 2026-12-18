create or replace function public.create_partnership_invitation(
  recipient_email text
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  partner_space_id uuid;
  invitation_id uuid;
  active_count integer;
begin
  if recipient_email is null or btrim(recipient_email) = '' then
    raise exception 'Recipient email is required';
  end if;

  select count(distinct s.id)
  into active_count
  from public.spiritual_spaces s
  join public.space_members m1 on m1.space_id = s.id
  join public.space_members m2 on m2.space_id = s.id
  where s.created_by = auth.uid()
    and s.space_type = 'partnership'
    and m1.status = 'active'
    and m2.status = 'active';

  if active_count >= 1 then
    raise exception 'A partnership is already active';
  end if;

  insert into public.spiritual_spaces (name, space_type, created_by)
  values ('Our spiritual partnership', 'partnership', auth.uid())
  returning id into partner_space_id;

  insert into public.space_members (space_id, user_id, role, status)
  values (partner_space_id, auth.uid(), 'owner', 'active');

  insert into public.space_invitations (
    space_id,
    invited_by,
    recipient_email,
    token_hash,
    status,
    expires_at
  )
  values (
    partner_space_id,
    auth.uid(),
    lower(btrim(recipient_email)),
    encode(gen_random_bytes(32), 'hex'),
    'pending',
    now() + interval '7 days'
  )
  returning id into invitation_id;

  return invitation_id;
end;
$$;

revoke all on function public.create_partnership_invitation(text) from public;
grant execute on function public.create_partnership_invitation(text) to authenticated;

create or replace function public.accept_partnership_invitation(
  invitation_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  invitation public.space_invitations%rowtype;
  member_count integer;
begin
  select *
  into invitation
  from public.space_invitations
  where id = invitation_id
    and status = 'pending'
    and expires_at > now()
  for update;

  if not found then
    raise exception 'Invitation is invalid or expired';
  end if;

  if lower(invitation.recipient_email) <>
     lower(coalesce((select email from auth.users where id = auth.uid()), '')) then
    raise exception 'Invitation is for a different account';
  end if;

  select count(*)
  into member_count
  from public.space_members
  where space_id = invitation.space_id
    and status = 'active';

  if member_count >= 2 then
    raise exception 'Partnership already has two active members';
  end if;

  insert into public.space_members (
    space_id,
    user_id,
    role,
    status
  )
  values (
    invitation.space_id,
    auth.uid(),
    'member',
    'active'
  )
  on conflict (space_id, user_id) do update
    set status = 'active';

  update public.space_invitations
  set status = 'accepted',
      recipient_id = auth.uid(),
      accepted_at = now()
  where id = invitation_id;

  return invitation.space_id;
end;
$$;

revoke all on function public.accept_partnership_invitation(uuid) from public;
grant execute on function public.accept_partnership_invitation(uuid) to authenticated;

create or replace function public.leave_partnership(
  target_space_id uuid
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.space_members
  set status = 'left'
  where space_id = target_space_id
    and user_id = auth.uid();

  update public.space_invitations
  set status = 'revoked'
  where space_id = target_space_id
    and status = 'pending';
end;
$$;

revoke all on function public.leave_partnership(uuid) from public;
grant execute on function public.leave_partnership(uuid) to authenticated;

create policy "invited recipient reads invitation"
  on public.space_invitations
  for select using (
    invited_by = auth.uid()
    or recipient_id = auth.uid()
    or lower(recipient_email) = lower(coalesce(
      (select email from auth.users where id = auth.uid()),
      ''
    ))
  );
