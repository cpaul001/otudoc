begin;

-- Firebase tokens without a custom role use Postgres's anon role.
-- Require a Firebase user token before that role can access OTUDoc data.
create policy "Require OTUDoc Firebase identity for unclaimed resource access"
  on public.course_resources as restrictive for all to anon
  using (
    (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and (select auth.jwt()->>'aud') = 'otudocs-f6b57'
    and nullif((select auth.jwt()->>'sub'), '') is not null
    and nullif((select auth.jwt()->>'email'), '') is not null
  );

create policy "Require OTUDoc Firebase identity for unclaimed PDF access"
  on storage.objects as restrictive for all to anon
  using (
    bucket_id <> 'course-pdfs'
    or (
      (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
      and (select auth.jwt()->>'aud') = 'otudocs-f6b57'
      and nullif((select auth.jwt()->>'sub'), '') is not null
      and nullif((select auth.jwt()->>'email'), '') is not null
    )
  );

grant select, insert, delete on public.course_resources to anon;
grant update (removed_at) on public.course_resources to anon;

alter policy "Read visible resources and own removed resources"
  on public.course_resources to authenticated, anon;
alter policy "Publish own PDF resources"
  on public.course_resources to authenticated, anon;
alter policy "Hide or restore own resources"
  on public.course_resources to authenticated, anon;
alter policy "Purge own removed resources"
  on public.course_resources to authenticated, anon;

alter policy "Upload own course PDFs" on storage.objects to authenticated, anon;
alter policy "Read own or published course PDFs"
  on storage.objects to authenticated, anon;
alter policy "Delete own course PDFs" on storage.objects to authenticated, anon;

commit;
