-- Tables for the Jira support-ops pipeline (Postgres).
-- From the build spec. The workflow writes exactly these column names.
-- Column types were not read back from the live database.

create schema if not exists jsm_ops;

-- One row per Jira request. The primary key makes a second pull update, not duplicate.
create table if not exists jsm_ops.tickets (
  issue_key        text primary key,
  issue_id         text,
  request_type_id  text,
  summary          text,
  status           text,
  priority         text,
  created_at       timestamptz,
  updated_at       timestamptz,
  resolved_at      timestamptz,
  pulled_at        timestamptz
);

-- One row per failed call, retry or guard stop.
create table if not exists jsm_ops.sync_errors (
  id           serial primary key,
  occurred_at  timestamptz default now(),
  call_name    text,
  status_code  int,
  message      text
);

-- One row (id = 1): when the last clean pull started. Empty means the next run is a full pull.
create table if not exists jsm_ops.sync_state (
  id              int primary key,
  last_pulled_at  timestamptz
);
