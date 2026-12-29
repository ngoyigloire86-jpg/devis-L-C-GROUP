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

grant select, insert, update on public.quotes to authenticated;
grant usage on schema public to authenticated;
