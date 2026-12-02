-- Let a reviewer claim a locale when nobody holds a live checkout.
-- claim_locale_lease is security invoker and does INSERT ... ON CONFLICT DO UPDATE.
-- Postgres checks the UPDATE policy USING expression against the existing row
-- before that write. The old expression allowed only the current holder or a
-- project admin, so an expired lease still stored under someone else failed
-- with "new row violates row-level security policy (USING expression)".
-- A live holder (until > now()) who is someone else still fails USING. The
-- function returns that row instead of taking the lock. SELECT stays open to
-- project members so that early return can see the row.

drop policy if exists locale_leases_update on public.locale_leases;

create policy locale_leases_update on public.locale_leases
  for update to authenticated
  using (
    holder_id = (select auth.uid())
    or (select app.is_project_admin(project_id, (select auth.uid())))
    or (
      until <= now()
      and (select app.can_review(project_id, locale, (select auth.uid())))
    )
  )
  with check (
    holder_id = (select auth.uid())
    or (select app.is_project_admin(project_id, (select auth.uid())))
  );
