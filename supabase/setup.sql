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

create table if not exists public.quote_number_sequences (
    quote_date date primary key,
    last_number integer not null check (last_number > 0)
);

revoke all on table public.quote_number_sequences from public, anon, authenticated;

insert into public.quote_number_sequences as sequences (quote_date, last_number)
select to_date(matches.number_parts[1], 'YYYYMMDD'), max(matches.number_parts[2]::integer)
from public.quotes
cross join lateral regexp_match(quote_number, '^DEV-([0-9]{8})-([0-9]+)$') as matches(number_parts)
group by matches.number_parts[1]
on conflict (quote_date) do update
set last_number = greatest(sequences.last_number, excluded.last_number);

create or replace function public.assign_quote_number()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
    quote_date date;
    next_number integer;
begin
    quote_date := (
        coalesce((new.data ->> 'quote_date')::timestamptz, pg_catalog.now())
        at time zone 'Africa/Brazzaville'
    )::date;

    insert into public.quote_number_sequences as sequences (quote_date, last_number)
    values (quote_date, 1)
    on conflict (quote_date) do update
    set last_number = sequences.last_number + 1
    returning last_number into next_number;

    new.quote_number := 'DEV-' || pg_catalog.to_char(quote_date, 'YYYYMMDD') || '-' ||
        pg_catalog.lpad(next_number::text, greatest(4, pg_catalog.length(next_number::text)), '0');
    return new;
end;
$$;

revoke all on function public.assign_quote_number() from public, anon, authenticated;

drop trigger if exists assign_quote_number on public.quotes;

create trigger assign_quote_number
    before insert on public.quotes
    for each row execute function public.assign_quote_number();

grant select, insert, update on public.quotes to authenticated;
grant usage on schema public to authenticated;
