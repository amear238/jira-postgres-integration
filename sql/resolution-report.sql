-- Resolution time by request type and priority, for docs/resolution-report.md.
-- Read-only. Resolution time = resolved_at minus created_at, in minutes; only resolved tickets count toward it.
-- One row per request type, one per request type and priority, and one for all tickets.
-- resolved_before_created is the integrity check: it should be 0 in every row.
select
  case when grouping(request_type_id) = 1 then 'all' else request_type_id end as request_type,
  case when grouping(priority) = 1 then 'all' else priority end as priority,
  count(*) as tickets,
  count(resolved_at) as resolved,
  round((percentile_cont(0.5) within group (order by extract(epoch from (resolved_at - created_at)) / 60))::numeric, 1) as median_min,
  round((max(extract(epoch from (resolved_at - created_at)) / 60))::numeric, 1) as slowest_min,
  count(*) filter (where resolved_at < created_at) as resolved_before_created,
  string_agg(distinct status, ', ' order by status) as statuses
from jsm_ops.tickets
group by grouping sets ((request_type_id), (request_type_id, priority), ())
order by request_type, priority;
