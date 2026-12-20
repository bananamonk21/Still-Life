create table public.still_life_runs (
    event_id uuid primary key,
    received_at timestamptz not null default now(),
    round_no integer not null check (round_no >= 1),
    result text not null check (result in ('Caught', 'Escaped')),
    scanned integer not null check (scanned between 0 and 3),
    seconds numeric not null check (seconds >= 0 and seconds < 100000000),
    mode text not null check (
        mode ~ '^(Gentle|Normal|Hard)_(one|pair)_(solo|duo)_(123|213)$'
    ),
    source text not null check (source in ('studio', 'live')),
    check ((result = 'Escaped') = (scanned = 3))
);

alter table public.still_life_runs enable row level security;
revoke all on public.still_life_runs from public, anon, authenticated;
grant insert, select on public.still_life_runs to service_role;
