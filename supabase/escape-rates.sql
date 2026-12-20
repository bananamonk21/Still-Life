select mode,
       count(*) as completed_rounds,
       count(*) filter (where result = 'Escaped') as escapes,
       round(100.0 * count(*) filter (where result = 'Escaped')
             / count(*), 1) as escape_pct,
       round(avg(seconds) filter (where result = 'Escaped'), 2) as avg_escape_seconds
from public.still_life_runs
where source = 'live'
group by mode
order by completed_rounds desc;
