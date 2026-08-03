# Supabase SQL scripts

This repo has no migrations folder — schema is managed Supabase-side (see `CLAUDE.md`).
Scripts here are one-off DDL to paste into the Supabase dashboard's SQL Editor, in order.

| Script | Purpose |
|---|---|
| `001_expense_module_tables.sql` | `expense_categories`, `expenses`, `attachments`, `expense_attachments` |
| `002_expense_storage_bucket.sql` | `attachments` storage bucket + object policies |

Both are idempotent (`if not exists`, `on conflict do nothing`, `drop policy if exists`) — safe to re-run.
