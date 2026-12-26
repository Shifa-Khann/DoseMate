-- Medicine Reminder App: complete Supabase schema.
-- Run once in Supabase Dashboard > SQL Editor, or with `supabase db push`.
-- Every table has Row Level Security: users can only reach their own rows.

-- ---------- helpers ----------
create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- ---------- profiles ----------
create table public.profiles (
  id            uuid primary key references auth.users(id) on delete cascade,
  name          text not null default '',
  date_of_birth date check (date_of_birth > '1900-01-01'),   -- age is calculated from this
  avatar_path   text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- A profile row is created automatically at sign up.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'name', ''));
  return new;
end $$;
revoke execute on function public.handle_new_user() from public;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- prescriptions ----------
create table public.prescriptions (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null default auth.uid() references auth.users(id) on delete cascade,
  image_path        text not null,
  prescription_date date,
  doctor_name       text,
  doctor_details    text,
  notes             text,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  unique (id, user_id)
);

-- ---------- medicines ----------
create table public.medicines (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null default auth.uid() references auth.users(id) on delete cascade,
  prescription_id uuid,
  name            text not null check (length(trim(name)) between 1 and 120),
  generic_name    text,                       -- used for drug information lookups
  dosage          text not null,              -- as written, e.g. "500 mg" or "5 ml"
  type            text not null check (type in
                    ('tablet','capsule','syrup','injection','drops','cream')),
  start_date      date not null default current_date,
  end_date        date,                       -- null = ongoing
  instructions    text,
  doctor_name     text,
  image_path      text,
  is_archived     boolean not null default false,  -- "delete" hides it but keeps history
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  check (end_date is null or end_date >= start_date),
  unique (id, user_id),
  foreign key (prescription_id, user_id)
    references public.prescriptions (id, user_id) on delete set null (prescription_id)
);
create index medicines_user_idx on public.medicines (user_id, is_archived);

-- ---------- reminders ----------
-- One row = one time of day. Rows are never edited: a change closes the old row
-- (valid_to) and adds a new one, so past adherence figures never change.
create table public.reminders (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users(id) on delete cascade,
  medicine_id   uuid not null,
  reminder_time time not null,                -- wall clock time on the phone
  frequency     text not null default 'daily' check (frequency in ('daily','weekly','interval')),
  days_of_week  smallint[] not null default '{}',   -- 1 = Monday .. 7 = Sunday, for 'weekly'
  interval_days smallint,                     -- every N days from the start date, for 'interval'
  dose_quantity numeric(8,2) not null default 1 check (dose_quantity > 0), -- stock units per dose
  valid_from    timestamptz not null default now(),
  valid_to      timestamptz,                  -- null = active
  created_at    timestamptz not null default now(),
  check (days_of_week <@ array[1,2,3,4,5,6,7]::smallint[]),
  check (frequency <> 'weekly' or cardinality(days_of_week) > 0),
  check (frequency <> 'interval' or (interval_days is not null and interval_days between 2 and 365)),
  unique (id, user_id),
  foreign key (medicine_id, user_id)
    references public.medicines (id, user_id) on delete cascade
);
create index reminders_medicine_idx on public.reminders (medicine_id);
create index reminders_user_idx on public.reminders (user_id);

-- ---------- dose logs ----------
-- Only confirmed doses are stored. "Upcoming" and "missed" are calculated by the app.
create table public.dose_logs (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null default auth.uid() references auth.users(id) on delete cascade,
  reminder_id    uuid not null,
  scheduled_date date not null,               -- local calendar date of the dose
  scheduled_at   timestamptz not null,
  status         text not null check (status in ('taken','skipped')),
  taken_at       timestamptz,
  stock_deducted numeric(8,2) not null default 0,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (reminder_id, scheduled_date),
  foreign key (reminder_id, user_id)
    references public.reminders (id, user_id) on delete cascade
);
create index dose_logs_user_date_idx on public.dose_logs (user_id, scheduled_date);

-- ---------- stock ----------
create table public.medicine_stock (
  medicine_id  uuid primary key,
  user_id      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  quantity     numeric(10,2) not null default 0 check (quantity >= 0),  -- 0 = out of stock
  min_quantity numeric(10,2) not null default 5 check (min_quantity >= 0),
  expiry_date  date,
  updated_at   timestamptz not null default now(),
  foreign key (medicine_id, user_id)
    references public.medicines (id, user_id) on delete cascade
);
create index medicine_stock_user_idx on public.medicine_stock (user_id);

-- ---------- AI ----------
create table public.ai_conversations (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  message    text not null check (length(message) <= 2000),
  response   text not null,
  sources    jsonb not null default '[]',
  created_at timestamptz not null default now()
);
create index ai_conversations_user_idx on public.ai_conversations (user_id, created_at desc);

create table public.ai_usage (
  user_id  uuid not null references auth.users(id) on delete cascade,
  day      date not null default current_date,
  requests integer not null default 0,
  primary key (user_id, day)
);

-- ---------- updated_at triggers ----------
do $$
declare t text;
begin
  foreach t in array array['profiles','prescriptions','medicines','dose_logs','medicine_stock'] loop
    execute format('create trigger set_updated_at before update on public.%I
                    for each row execute function public.set_updated_at()', t);
  end loop;
end $$;

-- ---------- Row Level Security ----------
alter table public.profiles enable row level security;
alter table public.ai_usage enable row level security;
create policy "own profile: read"   on public.profiles for select to authenticated
  using (id = (select auth.uid()));
create policy "own profile: update" on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy "own usage: read"     on public.ai_usage for select to authenticated
  using (user_id = (select auth.uid()));

do $$
declare t text;
begin
  foreach t in array array['prescriptions','medicines','reminders','dose_logs',
                           'medicine_stock','ai_conversations'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy "own rows" on public.%I for all to authenticated
                    using (user_id = (select auth.uid()))
                    with check (user_id = (select auth.uid()))', t);
  end loop;
end $$;

revoke all on all tables in schema public from anon;
revoke all on public.profiles, public.ai_usage from authenticated;
grant select, update on public.profiles to authenticated;
grant select on public.ai_usage to authenticated;   -- only consume_ai_quota() may write
grant select, insert, update, delete on
  public.prescriptions, public.medicines, public.reminders, public.dose_logs,
  public.medicine_stock, public.ai_conversations to authenticated;

-- ---------- functions called by the app ----------

-- Record a dose and adjust stock in one transaction. Safe to call twice.
create or replace function public.log_dose(
  p_reminder_id uuid, p_scheduled_date date, p_scheduled_at timestamptz,
  p_status text, p_taken_at timestamptz default now()
) returns public.dose_logs
language plpgsql security invoker set search_path = '' as $$
declare
  v_rem public.reminders;
  v_log public.dose_logs;
  v_new boolean;
  v_available numeric;
  v_deduct numeric := 0;
begin
  if p_status not in ('taken','skipped') then
    raise exception 'Invalid status: %', p_status;
  end if;
  select * into v_rem from public.reminders where id = p_reminder_id;
  if not found then raise exception 'Reminder not found'; end if;

  insert into public.dose_logs (user_id, reminder_id, scheduled_date, scheduled_at, status, taken_at)
  values (v_rem.user_id, p_reminder_id, p_scheduled_date, p_scheduled_at, p_status,
          case when p_status = 'taken' then p_taken_at end)
  on conflict (reminder_id, scheduled_date) do nothing;
  v_new := found;

  select * into v_log from public.dose_logs
   where reminder_id = p_reminder_id and scheduled_date = p_scheduled_date for update;
  if not v_new and v_log.status = p_status then
    return v_log;                              -- repeat of the same action: nothing to do
  end if;

  select quantity + v_log.stock_deducted into v_available
    from public.medicine_stock where medicine_id = v_rem.medicine_id for update;
  if found then
    if p_status = 'taken' then v_deduct := least(v_rem.dose_quantity, v_available); end if;
    update public.medicine_stock set quantity = v_available - v_deduct
     where medicine_id = v_rem.medicine_id;
  end if;

  update public.dose_logs
     set status = p_status, stock_deducted = v_deduct,
         taken_at = case when p_status = 'taken' then p_taken_at end
   where id = v_log.id returning * into v_log;
  return v_log;
end $$;

-- Undo a taken/skipped dose and give the stock back.
create or replace function public.undo_dose(p_reminder_id uuid, p_scheduled_date date)
returns void language plpgsql security invoker set search_path = '' as $$
declare v_deducted numeric; v_medicine uuid;
begin
  delete from public.dose_logs
   where reminder_id = p_reminder_id and scheduled_date = p_scheduled_date
   returning stock_deducted into v_deducted;
  if not found then return; end if;
  select medicine_id into v_medicine from public.reminders where id = p_reminder_id;
  update public.medicine_stock set quantity = quantity + v_deducted where medicine_id = v_medicine;
end $$;

-- Replace a medicine's active reminders. Unchanged ones are left alone, removed ones are
-- closed, new ones are added. p_reminders is a JSON array of
-- {"reminder_time":"09:00","frequency":"daily","days_of_week":[],"interval_days":null,"dose_quantity":1}
create or replace function public.sync_reminders(p_medicine_id uuid, p_reminders jsonb)
returns setof public.reminders
language plpgsql security invoker set search_path = '' as $$
declare v_user uuid; v_item jsonb; v_id uuid; v_keep uuid[] := '{}'; v_days smallint[];
begin
  select user_id into v_user from public.medicines where id = p_medicine_id for update;
  if not found then raise exception 'Medicine not found'; end if;

  for v_item in select * from jsonb_array_elements(p_reminders) loop
    select coalesce(array_agg(d::smallint order by d::smallint), '{}') into v_days
      from jsonb_array_elements_text(
        case when jsonb_typeof(v_item -> 'days_of_week') = 'array'
             then v_item -> 'days_of_week' else '[]'::jsonb end) as d;

    v_id := null;
    select id into v_id from public.reminders
     where medicine_id = p_medicine_id and valid_to is null and not (id = any (v_keep))
       and reminder_time = (v_item ->> 'reminder_time')::time
       and frequency = coalesce(v_item ->> 'frequency', 'daily')
       and days_of_week = v_days
       and interval_days is not distinct from (v_item ->> 'interval_days')::smallint
       and dose_quantity = coalesce((v_item ->> 'dose_quantity')::numeric, 1)
     limit 1;
    if v_id is null then
      insert into public.reminders
        (user_id, medicine_id, reminder_time, frequency, days_of_week, interval_days, dose_quantity)
      values (v_user, p_medicine_id, (v_item ->> 'reminder_time')::time,
              coalesce(v_item ->> 'frequency', 'daily'), v_days,
              (v_item ->> 'interval_days')::smallint,
              coalesce((v_item ->> 'dose_quantity')::numeric, 1))
      returning id into v_id;
    end if;
    v_keep := v_keep || v_id;
  end loop;

  update public.reminders set valid_to = now()
   where medicine_id = p_medicine_id and valid_to is null and not (id = any (v_keep));
  return query select * from public.reminders
   where medicine_id = p_medicine_id and valid_to is null order by reminder_time;
end $$;

-- Counts one AI request for the signed-in user. Returns false when the daily limit is reached.
create or replace function public.consume_ai_quota()
returns boolean language plpgsql security definer set search_path = '' as $$
declare v_limit constant integer := 40; v_count integer;
begin
  if auth.uid() is null then return false; end if;
  insert into public.ai_usage as u (user_id, day, requests)
  values (auth.uid(), current_date, 1)
  on conflict (user_id, day) do update set requests = u.requests + 1 where u.requests < v_limit
  returning requests into v_count;
  return v_count is not null;
end $$;

revoke execute on function
  public.log_dose(uuid, date, timestamptz, text, timestamptz), public.undo_dose(uuid, date),
  public.sync_reminders(uuid, jsonb), public.consume_ai_quota() from public, anon;
grant execute on function
  public.log_dose(uuid, date, timestamptz, text, timestamptz), public.undo_dose(uuid, date),
  public.sync_reminders(uuid, jsonb), public.consume_ai_quota() to authenticated;

-- ---------- Storage: private buckets, files stored as {user_id}/{uuid}.jpg ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('prescriptions',   'prescriptions',   false, 5242880, array['image/jpeg','image/png','image/webp']),
  ('medicine-images', 'medicine-images', false, 5242880, array['image/jpeg','image/png','image/webp']),
  ('avatars',         'avatars',         false, 2097152, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

create policy "medicine app: own files" on storage.objects for all to authenticated
  using (bucket_id in ('prescriptions','medicine-images','avatars')
         and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id in ('prescriptions','medicine-images','avatars')
         and (storage.foldername(name))[1] = (select auth.uid())::text);
