create table if not exists public.quotes (
    id uuid primary key default gen_random_uuid(),
    quote_number text not null,
    status text not null default 'draft' check (status in ('draft', 'validated')),
    data jsonb not null,
    created_by uuid not null default auth.uid() references auth.users(id) on delete cascade,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    validated_at timestamptz
);

alter table public.quotes enable row level security;

drop policy if exists "Agents can read their own quotes" on public.quotes;
drop policy if exists "Agents can create their own quotes" on public.quotes;
drop policy if exists "Agents can update their own quotes" on public.quotes;
drop policy if exists "Agents can delete their own drafts" on public.quotes;

create policy "Agents can read their own quotes"
    on public.quotes for select to authenticated
    using (created_by = (select auth.uid()));

create policy "Agents can create their own quotes"
    on public.quotes for insert to authenticated
    with check (created_by = (select auth.uid()));

create policy "Agents can update their own quotes"
    on public.quotes for update to authenticated
    using (created_by = (select auth.uid()))
    with check (created_by = (select auth.uid()));

create policy "Agents can delete their own drafts"
    on public.quotes for delete to authenticated
    using (created_by = (select auth.uid()) and status = 'draft');

create or replace function public.set_quote_updated_at()
returns trigger
language plpgsql
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;

drop trigger if exists set_quote_updated_at on public.quotes;

create trigger set_quote_updated_at
    before update on public.quotes
    for each row execute function public.set_quote_updated_at();

create table if not exists public.quote_number_counter (
    id smallint primary key default 1 check (id = 1),
    last_number bigint not null check (last_number >= 0)
);

revoke all on table public.quote_number_counter from public, anon, authenticated;

insert into public.quote_number_counter as counter (id, last_number)
select 1, coalesce(max(substring(quote_number from '^DEV-([0-9]+)$')::bigint), 0)
from public.quotes
where quote_number ~ '^DEV-[0-9]+$'
on conflict (id) do update
set last_number = greatest(counter.last_number, excluded.last_number);

create or replace function public.assign_quote_number()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
    next_number bigint;
begin
    insert into public.quote_number_counter as counter (id, last_number)
    values (1, 1)
    on conflict (id) do update
    set last_number = counter.last_number + 1
    returning last_number into next_number;

    new.quote_number := 'DEV-' ||
        pg_catalog.lpad(next_number::text, greatest(4, pg_catalog.length(next_number::text)), '0');
    return new;
end;
$$;

revoke all on function public.assign_quote_number() from public, anon, authenticated;

drop trigger if exists assign_quote_number on public.quotes;

create trigger assign_quote_number
    before insert on public.quotes
    for each row execute function public.assign_quote_number();

grant select, insert, update, delete on public.quotes to authenticated;
grant usage on schema public to authenticated;
