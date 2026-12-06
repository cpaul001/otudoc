begin;
alter table public.otu_resources add column heart_count bigint not null default 0;
create table public.otu_hearts (
  resource bigint not null references public.otu_resources(id) on delete cascade,
  student text not null default public.otu_uid(),
  primary key (resource, student)
);
alter table public.otu_hearts enable row level security;
revoke all on public.otu_hearts from public, anon, authenticated;
grant select, delete on public.otu_hearts to anon, authenticated;
grant insert(resource) on public.otu_hearts to anon, authenticated;
create policy own_heart on public.otu_hearts for all
  using (student = public.otu_uid() and exists (
    select 1 from public.otu_resources r where r.id = resource and r.ready
  ))
  with check (student = public.otu_uid() and exists (
    select 1 from public.otu_resources r where r.id = resource and r.ready
  ));

create function public.otu_update_heart_count() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    update public.otu_resources set heart_count = heart_count + 1 where id = new.resource;
  else
    update public.otu_resources set heart_count = heart_count - 1 where id = old.resource;
  end if;
  return null;
end;
$$;
revoke all on function public.otu_update_heart_count() from public, anon, authenticated;
create trigger count_hearts after insert or delete on public.otu_hearts
  for each row execute function public.otu_update_heart_count();
commit;
