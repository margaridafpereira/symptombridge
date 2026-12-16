-- SymptomBridge: the database a real deployment would need.
--
-- NOT USED BY THE DEMO. The demo keeps everything in the browser, with
-- made-up clinicians and access rules that can be bypassed. This file is the
-- design for a server: PostgreSQL (for example Supabase, in an EU region),
-- where access is enforced by the database itself (row-level security), not
-- by the app, and the audit log can only be appended to.
--
-- It assumes an identity provider (the institution's single sign-on) that
-- puts the clinician's id in auth.uid().

-- Clinicians, from the institution's directory.
create table clinician (
  id          uuid primary key,              -- = auth.uid() of the signed-in user
  name        text not null,
  role        text not null,                 -- e.g. 'General practice', 'Rheumatology'
  service     text not null
);

-- Patients: pseudonymous here. The identity (name, health number) lives in
-- the clinical record; this table holds a reference to it.
create table patient (
  id            uuid primary key default gen_random_uuid(),
  record_ref    text not null unique,         -- pointer into the clinical record, not the health number
  birth_year    int,
  created_at    timestamptz not null default now()
);

-- Who looks after whom: the access rule.
create table care_team (
  patient_id    uuid references patient(id) on delete cascade,
  clinician_id  uuid references clinician(id),
  since         timestamptz not null default now(),
  primary key (patient_id, clinician_id)
);

-- Pre-visits and consultation reports, as frozen snapshots.
create table report (
  id            uuid primary key default gen_random_uuid(),
  patient_id    uuid not null references patient(id) on delete cascade,
  kind          text not null check (kind in ('pre_visit', 'consultation')),
  lang          text not null check (lang in ('pt', 'en')),
  created_at    timestamptz not null default now(),
  created_by    uuid references clinician(id),  -- null when the patient sent it
  findings      jsonb not null,                 -- coded findings: concept, present, the patient's words
  red_flags     jsonb not null,
  hypotheses    jsonb not null,
  assessment    text not null default '',
  plan          text not null default '',
  transcript    text not null
);

-- Emergency ("break-glass") access: time-limited, with a reason.
create table break_glass (
  id            uuid primary key default gen_random_uuid(),
  clinician_id  uuid not null references clinician(id),
  reason        text not null check (length(trim(reason)) > 0),
  started_at    timestamptz not null default now(),
  expires_at    timestamptz not null default now() + interval '1 hour'
);

-- Every read, change and export, and every call to the AI model.
create table audit_log (
  id            bigint generated always as identity primary key,
  at            timestamptz not null default now(),
  clinician_id  uuid references clinician(id),  -- null for what the patient sends
  action        text not null,                  -- open_record, save_report, export_fhir, break_glass, model_call…
  patient_id    uuid references patient(id),
  model         text,                           -- for model calls: model and version
  chars_sent    int,                            -- size of the request, identifiers already removed
  cost_eur      numeric(10, 5)                  -- what the call cost, for tracing use per clinician and service
);

-- Append-only: nobody updates or deletes the log, not even its owner.
revoke update, delete on audit_log from public;
create rule audit_log_no_update as on update to audit_log do instead nothing;
create rule audit_log_no_delete as on delete to audit_log do instead nothing;

-- Model use per clinician and day: the "consumption" view.
create view model_usage as
  select date_trunc('day', at) as day, clinician_id, count(*) as calls, sum(chars_sent) as chars, sum(cost_eur) as cost_eur
  from audit_log where action in ('model_call', 'model_notes')
  group by 1, 2;

-- ---------------------------------------------------------------------------
-- Access, enforced by the database: a clinician sees a patient only if they
-- are in the care team, or during their own active emergency access.

create function can_see(p uuid) returns boolean language sql stable as $$
  select exists (select 1 from care_team where patient_id = p and clinician_id = auth.uid())
      or exists (select 1 from break_glass where clinician_id = auth.uid() and now() < expires_at)
$$;

alter table patient enable row level security;
alter table report enable row level security;
alter table care_team enable row level security;
alter table audit_log enable row level security;
alter table break_glass enable row level security;

create policy patient_read on patient for select using (can_see(id));
create policy report_read on report for select using (can_see(patient_id));
create policy report_write on report for insert with check (can_see(patient_id) and created_by = auth.uid());
create policy care_team_read on care_team for select using (can_see(patient_id));
create policy break_glass_own on break_glass for all using (clinician_id = auth.uid()) with check (clinician_id = auth.uid());

-- Clinicians can add to the log (as themselves) but never read others' entries;
-- reading the log is for the data protection officer's role, outside this file.
create policy audit_insert on audit_log for insert with check (clinician_id = auth.uid() or clinician_id is null);

-- Every read of a report is logged by the database, not trusted to the app:
-- clinicians can't select reports directly, only through this function, which
-- checks the same access rule and writes the log entry before returning.
create function read_report(report_id uuid) returns report language plpgsql security definer set search_path = public as $$
declare
  r report;
begin
  select * into r from report where id = report_id;
  if not found or not can_see(r.patient_id) then
    return null;
  end if;
  insert into audit_log (clinician_id, action, patient_id) values (auth.uid(), 'read_report', r.patient_id);
  return r;
end $$;
revoke select on report from authenticated;  -- reads go through read_report()
grant execute on function read_report(uuid) to authenticated;
