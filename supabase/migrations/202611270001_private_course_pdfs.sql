begin;

-- Initial storage milestone: students can upload and reopen their own PDFs.
-- A separate course membership policy will be needed for classmate access.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('course-pdfs', 'course-pdfs', false, 10485760, array['application/pdf']);

create policy "OTUDOC students upload PDFs in their own folder"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'course-pdfs'
  and (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
  and (storage.foldername(name))[1] = (select auth.jwt()->>'sub')
  and lower(storage.extension(name)) = 'pdf'
);

create policy "OTUDOC students read PDFs in their own folder"
on storage.objects for select to authenticated
using (
  bucket_id = 'course-pdfs'
  and (select auth.jwt()->>'iss') = 'https://securetoken.google.com/otudocs-f6b57'
  and (storage.foldername(name))[1] = (select auth.jwt()->>'sub')
);

commit;
