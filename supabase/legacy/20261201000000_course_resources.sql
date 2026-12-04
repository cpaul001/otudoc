begin;

create table public.course_resources (
  id bigint generated always as identity primary key,
  course_code text not null check (course_code in (
    'CSCI 3101U', 'CSCI 2010U', 'INFR 2820U', 'CSCI 3070U'
  )),
  title text not null check (char_length(trim(title)) between 3 and 80),
  resource_type text not null check (resource_type in (
    'notes', 'practice', 'syllabus', 'assignment', 'exam'
  )),
  semester text not null,
  material_date date not null,
  page_count integer check (page_count > 0),
  description text not null default '' check (char_length(description) <= 300),
  uploader_id text not null,
  uploader_email text not null,
  object_path text not null unique,
  file_name text not null,
  file_size_bytes integer not null check (file_size_bytes between 1 and 10485760),
  uploaded_at timestamptz not null default now(),
  removed_at timestamptz,
  check (split_part(object_path, '/', 1) = uploader_id),
  check (split_part(object_path, '/', 2) ~ '^[a-f0-9]{32}[.]pdf$'),
  check (split_part(object_path, '/', 3) = '')
);

create index course_resources_active_course
  on public.course_resources (course_code, uploaded_at desc)
  where removed_at is null;

alter table public.course_resources enable row level security;

revoke all on public.course_resources from anon, authenticated;
grant select, insert, delete on public.course_resources to authenticated;
grant update (removed_at) on public.course_resources to authenticated;

create policy "Read visible resources and own removed resources"
  on public.course_resources for select to authenticated
  using (
    (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and (removed_at is null or uploader_id = (select auth.jwt()->>'sub'))
  );

create policy "Publish own PDF resources"
  on public.course_resources for insert to authenticated
  with check (
    (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and uploader_id = (select auth.jwt()->>'sub')
    and uploader_email = (select auth.jwt()->>'email')
    and removed_at is null
  );

create policy "Hide or restore own resources"
  on public.course_resources for update to authenticated
  using (
    (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and uploader_id = (select auth.jwt()->>'sub')
  )
  with check (
    (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and uploader_id = (select auth.jwt()->>'sub')
  );

create policy "Purge own removed resources"
  on public.course_resources for delete to authenticated
  using (
    (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and removed_at is not null
    and uploader_id = (select auth.jwt()->>'sub')
  );

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('course-pdfs', 'course-pdfs', false, 10485760, array['application/pdf'])
on conflict (id) do nothing;

do $$
begin
  if not exists (
    select 1 from storage.buckets
    where id = 'course-pdfs'
      and not public
      and file_size_limit = 10485760
      and allowed_mime_types = array['application/pdf']
  ) then
    raise exception 'course-pdfs must be private, PDF-only and limited to 10 MB';
  end if;
end;
$$;

create policy "Upload own course PDFs"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'course-pdfs'
    and (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and (storage.foldername(name))[1] = (select auth.jwt()->>'sub')
    and cardinality(storage.foldername(name)) = 1
    and storage.filename(name) ~ '^[a-f0-9]{32}[.]pdf$'
  );

create policy "Read own or published course PDFs"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'course-pdfs'
    and (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and (
      (storage.foldername(name))[1] = (select auth.jwt()->>'sub')
      or exists (
        select 1 from public.course_resources as resource
        where resource.object_path = storage.objects.name
          and resource.removed_at is null
      )
    )
  );

create policy "Delete own course PDFs"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'course-pdfs'
    and (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
    and (storage.foldername(name))[1] = (select auth.jwt()->>'sub')
    and not exists (
      select 1 from public.course_resources as resource
      where resource.object_path = storage.objects.name
        and resource.removed_at is null
    )
  );

commit;
