-- Expense Module — schema
-- Paste into Supabase SQL Editor and run once.
-- No migrations folder in this repo (see CLAUDE.md) — schema is managed Supabase-side.
-- RLS is intentionally left disabled, matching every other table in this project
-- (app uses PIN-based custom auth, not Supabase Auth; anon key needs unrestricted access).

create extension if not exists pgcrypto;

-- 3.1 expense_categories ------------------------------------------------

create table if not exists expense_categories (
  id          uuid primary key default gen_random_uuid(),
  property_id uuid not null references properties(id),
  name        text not null,
  sort_order  int not null default 0,
  is_active   bool not null default true
);

create index if not exists idx_expense_categories_property
  on expense_categories (property_id)
  where is_active;

-- 3.2 expenses ------------------------------------------------------------

create table if not exists expenses (
  id            uuid primary key default gen_random_uuid(),
  property_id   uuid not null references properties(id),
  expense_date  date not null,
  category_id   uuid references expense_categories(id),
  description   text,
  amount        numeric(10, 2) not null,
  is_active     bool not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz
);

create index if not exists idx_expenses_property_date
  on expenses (property_id, expense_date)
  where is_active;

create index if not exists idx_expenses_category
  on expenses (category_id)
  where is_active;

-- 3.3 attachments — generic, reusable (file metadata only) ---------------
-- No column references "expense" or any owning entity on purpose —
-- see expense_attachments below for the per-feature link.

create table if not exists attachments (
  id            uuid primary key default gen_random_uuid(),
  property_id   uuid not null references properties(id),
  file_path     text not null,
  file_name     text not null,
  content_type  text,
  uploaded_at   timestamptz not null default now(),
  is_active     bool not null default true
);

create index if not exists idx_attachments_property
  on attachments (property_id)
  where is_active;

-- 3.4 expense_attachments — join table, expense-specific -----------------

create table if not exists expense_attachments (
  id            uuid primary key default gen_random_uuid(),
  expense_id    uuid not null references expenses(id),
  attachment_id uuid not null references attachments(id)
);

create index if not exists idx_expense_attachments_expense
  on expense_attachments (expense_id);

create index if not exists idx_expense_attachments_attachment
  on expense_attachments (attachment_id);

-- RLS stays disabled on all four tables (default for new Postgres tables) --
-- matching booking_groups / rooms / booking_types etc. in this project.
