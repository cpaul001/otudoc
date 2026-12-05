begin;

update storage.buckets
set allowed_mime_types = array['application/pdf', 'image/jpeg', 'image/png']
where id = 'course-pdfs' and not public;

alter policy submit on public.otu_resources with check (
  author = public.otu_uid()
  and exists (
    select 1 from public.otu_members m where m.course = otu_resources.course
  )
  and object_key ~ '^shared/[a-f0-9]{32}\.(pdf|jpg|png)$'
  and jsonb_typeof(details) = 'object'
);

commit;
