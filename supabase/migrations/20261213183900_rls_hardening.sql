create or replace function public.is_active_space_member(target_space_id uuid)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, public, extensions
as $$
  select exists (
    select 1
    from public.space_members m
    where m.space_id = target_space_id
      and m.user_id = auth.uid()
      and m.status = 'active'
  );
$$;

revoke all on function public.is_active_space_member(uuid) from public;
grant execute on function public.is_active_space_member(uuid) to authenticated;

drop policy if exists "member reads spiritual space" on public.spiritual_spaces;
drop policy if exists "creator creates spiritual space" on public.spiritual_spaces;
create policy "active members read partnership spaces"
  on public.spiritual_spaces for select
  using (public.is_active_space_member(spiritual_spaces.id));

drop policy if exists "member reads active membership" on public.space_members;
drop policy if exists "member updates active membership" on public.space_members;
create policy "members read their own and active peer memberships"
  on public.space_members for select
  using (
    user_id = auth.uid()
    or public.is_active_space_member(space_members.space_id)
  );

drop policy if exists "inviter creates invitation" on public.space_invitations;
drop policy if exists "recipient updates invitation" on public.space_invitations;
drop policy if exists "owner reads own invitations" on public.space_invitations;
drop policy if exists "invited recipient reads invitation" on public.space_invitations;
create policy "inviter and intended recipient read invitations"
  on public.space_invitations for select
  using (
    invited_by = auth.uid()
    or recipient_id = auth.uid()
    or lower(recipient_email) = lower(coalesce(auth.jwt()->>'email', ''))
  );

drop policy if exists "users own prayer rows" on public.prayer_requests;
create policy "owners and active partners read prayers"
  on public.prayer_requests for select
  using (
    owner_id = auth.uid()
    or (
      visibility = 'shared'
      and public.is_active_space_member(prayer_requests.space_id)
    )
  );
create policy "owners create prayers"
  on public.prayer_requests for insert
  with check (
    owner_id = auth.uid()
    and (
      (visibility = 'private' and space_id is null)
      or (
        visibility = 'shared'
        and space_id is not null
        and public.is_active_space_member(prayer_requests.space_id)
      )
    )
  );
create policy "owners update prayers"
  on public.prayer_requests for update
  using (owner_id = auth.uid())
  with check (
    owner_id = auth.uid()
    and (
      (visibility = 'private' and space_id is null)
      or (
        visibility = 'shared'
        and space_id is not null
        and public.is_active_space_member(prayer_requests.space_id)
      )
    )
  );
create policy "owners delete prayers"
  on public.prayer_requests for delete
  using (owner_id = auth.uid());

drop policy if exists "users own testimony rows" on public.testimonies;
create policy "owners and active partners read testimonies"
  on public.testimonies for select
  using (
    owner_id = auth.uid()
    or (
      visibility = 'shared'
      and public.is_active_space_member(testimonies.space_id)
    )
  );
create policy "owners create testimonies"
  on public.testimonies for insert
  with check (
    owner_id = auth.uid()
    and (
      (visibility = 'private' and space_id is null)
      or (
        visibility = 'shared'
        and space_id is not null
        and public.is_active_space_member(testimonies.space_id)
      )
    )
  );
create policy "owners update testimonies"
  on public.testimonies for update
  using (owner_id = auth.uid())
  with check (
    owner_id = auth.uid()
    and (
      (visibility = 'private' and space_id is null)
      or (
        visibility = 'shared'
        and space_id is not null
        and public.is_active_space_member(testimonies.space_id)
      )
    )
  );
create policy "owners delete testimonies"
  on public.testimonies for delete
  using (owner_id = auth.uid());

drop policy if exists "users own reflection rows" on public.reflections;
create policy "owners and active partners read reflections"
  on public.reflections for select
  using (
    owner_id = auth.uid()
    or (
      visibility = 'shared'
      and public.is_active_space_member(reflections.space_id)
    )
  );
create policy "owners create reflections"
  on public.reflections for insert
  with check (
    owner_id = auth.uid()
    and (
      (visibility = 'private' and space_id is null)
      or (
        visibility = 'shared'
        and space_id is not null
        and public.is_active_space_member(reflections.space_id)
      )
    )
  );
create policy "owners update reflections"
  on public.reflections for update
  using (owner_id = auth.uid())
  with check (
    owner_id = auth.uid()
    and (
      (visibility = 'private' and space_id is null)
      or (
        visibility = 'shared'
        and space_id is not null
        and public.is_active_space_member(reflections.space_id)
      )
    )
  );
create policy "owners delete reflections"
  on public.reflections for delete
  using (owner_id = auth.uid());

drop policy if exists "users own gratitude rows" on public.gratitude_entries;
create policy "owners and active partners read gratitude"
  on public.gratitude_entries for select
  using (
    owner_id = auth.uid()
    or (
      visibility = 'shared'
      and public.is_active_space_member(gratitude_entries.space_id)
    )
  );
create policy "owners create gratitude"
  on public.gratitude_entries for insert
  with check (
    owner_id = auth.uid()
    and (
      (visibility = 'private' and space_id is null)
      or (
        visibility = 'shared'
        and space_id is not null
        and public.is_active_space_member(gratitude_entries.space_id)
      )
    )
  );
create policy "owners update gratitude"
  on public.gratitude_entries for update
  using (owner_id = auth.uid())
  with check (
    owner_id = auth.uid()
    and (
      (visibility = 'private' and space_id is null)
      or (
        visibility = 'shared'
        and space_id is not null
        and public.is_active_space_member(gratitude_entries.space_id)
      )
    )
  );
create policy "owners delete gratitude"
  on public.gratitude_entries for delete
  using (owner_id = auth.uid());

drop policy if exists "testimony prayer links follow owned records"
  on public.testimony_prayers;
create policy "owners manage their testimony prayer links"
  on public.testimony_prayers for all
  using (exists (
    select 1 from public.testimonies t
    where t.id = testimony_prayers.testimony_id
      and t.owner_id = auth.uid()
  ))
  with check (
    exists (
      select 1 from public.testimonies t
      join public.prayer_requests p
        on p.id = testimony_prayers.prayer_request_id
      where t.id = testimony_prayers.testimony_id
        and t.owner_id = auth.uid()
        and p.owner_id = auth.uid()
    )
  );

alter table public.testimonies
  add constraint testimonies_visibility_space_check
  check (
    (visibility = 'private' and space_id is null)
    or (visibility = 'shared' and space_id is not null)
  ) not valid;
alter table public.reflections
  add constraint reflections_visibility_space_check
  check (
    (visibility = 'private' and space_id is null)
    or (visibility = 'shared' and space_id is not null)
  ) not valid;
alter table public.gratitude_entries
  add constraint gratitude_visibility_space_check
  check (
    (visibility = 'private' and space_id is null)
    or (visibility = 'shared' and space_id is not null)
  ) not valid;

create unique index if not exists one_pending_invitation_per_space
  on public.space_invitations(space_id)
  where status = 'pending';

create or replace function public.create_partnership_invitation(
  recipient_email text
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, public, extensions
as $$
declare
  inviter_id uuid := auth.uid();
  partner_space_id uuid;
  invitation_id uuid;
  inviter_email text;
begin
  if inviter_id is null then
    raise exception 'Authentication is required';
  end if;

  if recipient_email is null or btrim(recipient_email) = '' then
    raise exception 'Recipient email is required';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(inviter_id::text, 0)
  );

  select lower(u.email)
  into inviter_email
  from auth.users u
  where u.id = inviter_id;

  if lower(btrim(recipient_email)) = coalesce(inviter_email, '') then
    raise exception 'You cannot invite your own account';
  end if;

  update public.space_invitations
  set status = 'expired'
  where invited_by = inviter_id
    and status = 'pending'
    and expires_at <= now();

  if exists (
    select 1
    from public.space_members me
    join public.spiritual_spaces s on s.id = me.space_id
    join public.space_members peer
      on peer.space_id = s.id
      and peer.user_id <> me.user_id
      and peer.status = 'active'
    where me.user_id = inviter_id
      and me.status = 'active'
      and s.space_type = 'partnership'
  ) then
    raise exception 'An active partnership already exists';
  end if;

  if exists (
    select 1
    from public.space_invitations i
    where i.invited_by = inviter_id
      and i.status = 'pending'
      and i.expires_at > now()
  ) then
    raise exception 'A pending invitation already exists';
  end if;

  insert into public.spiritual_spaces (name, space_type, created_by)
  values ('Our spiritual partnership', 'partnership', inviter_id)
  returning id into partner_space_id;

  insert into public.space_members (space_id, user_id, role, status)
  values (partner_space_id, inviter_id, 'owner', 'active');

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
    inviter_id,
    lower(btrim(recipient_email)),
    encode(digest(gen_random_bytes(32), 'sha256'), 'hex'),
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
set search_path = pg_catalog, public
as $$
declare
  invite public.space_invitations%rowtype;
  active_members integer;
begin
  if auth.uid() is null then
    raise exception 'Authentication is required';
  end if;

  select *
  into invite
  from public.space_invitations i
  where i.id = invitation_id
    and i.status = 'pending'
    and i.expires_at > now()
  for update;

  if not found then
    raise exception 'Invitation is invalid or expired';
  end if;

  if invite.invited_by = auth.uid()
    or lower(invite.recipient_email) <>
      lower(coalesce(auth.jwt()->>'email', '')) then
    raise exception 'Invitation is for a different account';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(invite.space_id::text, 0)
  );

  select count(*)
  into active_members
  from public.space_members m
  where m.space_id = invite.space_id
    and m.status = 'active';

  if active_members >= 2 then
    raise exception 'Partnership already has two active members';
  end if;

  if exists (
    select 1
    from public.space_members m
    where m.space_id = invite.space_id
      and m.user_id = auth.uid()
      and m.status = 'active'
  ) then
    raise exception 'You are already a member of this partnership';
  end if;

  insert into public.space_members (space_id, user_id, role, status)
  values (invite.space_id, auth.uid(), 'member', 'active')
  on conflict (space_id, user_id) do update
    set status = 'active';

  update public.space_invitations
  set status = 'accepted',
      recipient_id = auth.uid(),
      accepted_at = now()
  where id = invitation_id;

  return invite.space_id;
end;
$$;

revoke all on function public.accept_partnership_invitation(uuid) from public;
grant execute on function public.accept_partnership_invitation(uuid) to authenticated;

create or replace function public.revoke_partnership_invitation(
  invitation_id uuid
)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  target_space_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentication is required';
  end if;

  update public.space_invitations
  set status = 'revoked'
  where id = invitation_id
    and invited_by = auth.uid()
    and status = 'pending'
  returning space_id into target_space_id;

  if target_space_id is null then
    raise exception 'Invitation is unavailable';
  end if;

  update public.space_members
  set status = 'left'
  where space_id = target_space_id
    and user_id = auth.uid();
end;
$$;

revoke all on function public.revoke_partnership_invitation(uuid) from public;
grant execute on function public.revoke_partnership_invitation(uuid) to authenticated;

create or replace function public.leave_partnership(
  target_space_id uuid
)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  changed_rows integer;
begin
  if auth.uid() is null then
    raise exception 'Authentication is required';
  end if;

  update public.space_members m
  set status = 'left'
  from public.spiritual_spaces s
  where m.space_id = target_space_id
    and m.user_id = auth.uid()
    and m.status = 'active'
    and s.id = m.space_id
    and s.space_type = 'partnership';

  get diagnostics changed_rows = row_count;
  if changed_rows = 0 then
    raise exception 'Active partnership membership not found';
  end if;

  update public.space_invitations i
  set status = 'revoked'
  where i.space_id = target_space_id
    and i.invited_by = auth.uid()
    and i.status = 'pending';
end;
$$;

revoke all on function public.leave_partnership(uuid) from public;
grant execute on function public.leave_partnership(uuid) to authenticated;
