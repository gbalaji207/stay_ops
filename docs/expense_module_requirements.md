# Expense Module — Requirements

**Product:** StayOps — Hospitality Income Tracker
**Feature:** Expense Logging
**Status:** Groomed, ready for implementation
**Date:** 2026-08-02

---

## 1. Context

StayOps currently tracks income (bookings) but has no way to log operating expenses (staff wages, supplies, repairs, utilities, etc.). Staff and admin users need a simple way to log day-to-day expenses as they happen, review/filter what's been logged, correct mistakes, and (for admins) manage the category taxonomy those expenses are tagged with.

This is a new, standalone module. It does **not** feed into Dashboard/Reports financial metrics (e.g. net revenue = income − expenses) in this phase — that integration is an intentionally deferred follow-up once the core log is validated in daily use.

---

## 2. Scope Summary

| Decision | Resolution |
|---|---|
| Attachments in v1? | Yes — receipt photos/files, built as a reusable subsystem (not expense-specific) |
| Who can edit/delete expenses? | Staff + Admin, any expense (no per-record ownership gating) |
| Delete semantics | Soft delete (`is_active`), consistent with every other table in the app |
| Dashboard/Reports integration this phase? | No — standalone log only |
| Navigation | New dedicated bottom-nav tab, visible to both roles |
| Expense category management | Admin (owner) only |

---

## 3. Data Model (Supabase)

### 3.1 `expense_categories`

Mirrors the existing `booking_types` / `booking_sources` config-table shape.

```
id            UUID PK
property_id   UUID FK -> properties
name          TEXT
sort_order    INT
is_active     BOOL default true
```

### 3.2 `expenses`

```
id                UUID PK
property_id       UUID FK -> properties
expense_date      DATE            -- date the expense was incurred
category_id       UUID FK -> expense_categories, nullable
description       TEXT
amount            NUMERIC(10,2)
is_active         BOOL default true   -- soft delete
created_at        TIMESTAMPTZ default now()
updated_at        TIMESTAMPTZ
```

### 3.3 `attachments` — generic, reusable (file metadata only)

Deliberately has no column pointing at "expense" or any other owning entity — that link lives in a separate per-feature join table (§3.4), so this table and its storage/upload code can be reused as-is by future modules (e.g. booking attachments).

```
id            UUID PK
property_id   UUID FK -> properties
file_path     TEXT      -- storage object path
file_name     TEXT      -- original filename, for display
content_type  TEXT
uploaded_at   TIMESTAMPTZ default now()
is_active     BOOL default true   -- soft delete
```

### 3.4 `expense_attachments` — join table (real FK, expense-specific)

```
id              UUID PK
expense_id      UUID FK -> expenses
attachment_id   UUID FK -> attachments
```

This is the only expense-specific piece of the attachments design. A future module needing attachments (e.g. bookings) would add its own equally-small join table (e.g. `booking_attachments`) pointing at the same shared `attachments` table — the file storage/upload machinery is reused; only this thin join table is duplicated per feature.

**Why a join table instead of a polymorphic `entity_type`/`entity_id` column on `attachments`:** this codebase relies heavily on PostgREST embedded selects via real foreign keys (e.g. `booking_days?select=*,booking_groups!inner(*)` — see the Supabase Query Conventions in `CLAUDE.md`). A polymorphic column can't be embedded that way and has no DB-level referential integrity or cascade delete. The join table preserves a real FK (`expenses?select=*,expense_attachments(attachments(*))`) and matches the existing convention, at the cost of one small extra table per feature that adopts attachments later.

### 3.5 Supabase Storage

Single shared bucket, e.g. `attachments`, path convention:

```
{property_id}/expense/{expense_id}/{uuid}-{filename}
```

(Per-module subfolder for organization; the bucket itself stays undifferentiated and reusable.)

This is genuinely new infrastructure for the app — no existing bucket, upload, or `image_picker`-style dependency exists in `pubspec.yaml` today (the only file-related package, `file_selector`, is used solely for CSV *export* in Reports). Required additions:

- Add `image_picker` (camera + gallery capture) to `pubspec.yaml`.
- Create the storage bucket + access policy in Supabase (manual/dashboard step — this repo has no migrations folder; schema is managed Supabase-side).

All queries/inserts follow the existing app convention: every read/write scoped by `property_id = AppConstants.propertyId`.

---

## 4. Roles & Permissions

| Action | Staff | Admin (Owner) |
|---|---|---|
| Log a new expense | ✅ | ✅ |
| View expense list + filters | ✅ | ✅ |
| Edit any expense | ✅ | ✅ |
| Delete (soft) any expense | ✅ | ✅ |
| Manage expense categories | ❌ | ✅ |

Category management follows the existing owner-only route guard pattern in `lib/app.dart`:
```dart
if (state.matchedLocation.startsWith('/settings')) {
  if (auth.role != UserRole.owner) return '/home';
}
```
— the same way the rest of `/settings/*` is already gated.

---

## 5. Screens & Flows

### 5.1 Expense List — `/expenses`

New bottom-nav tab, visible to both roles (owner: 6th tab; staff: 4th tab — exact ordering to be decided at implementation time).

- List of logged expenses, most recent first.
- **Filters:** date (single date or range — reuse `AppDateRangePicker` / the Reports-style period picker) and category (dropdown/chip, sourced from `ConfigCubit`'s active expense categories). Follow the filter-sheet pattern already used in the booking-type/source Reports screens (`DraggableScrollableSheet` with staged local state + Apply button).
- Each row shows: date, category, description (truncated), amount, attachment indicator (icon/count if any attachments exist).
- Tapping a row opens it for edit.
- Standard FAB (accent, `colors.accent`) to add a new expense, following the existing FAB pattern (`bookings_screen` / booking wizard).

### 5.2 Add / Edit Expense

Recommend a dedicated screen (rather than a bottom sheet) given the attachment picker needs room. Reuses:

- `AppDatePicker` — expense date
- `AppDropdownField<ExpenseCategory>` — category (searchable if the list grows)
- `AppTextField` — description (multiline) and amount (`prefixText: '₹ '`)
- New **reusable** attachment picker widget (e.g. `lib/shared/widgets/attachment_picker.dart`) — pick from camera or gallery via `image_picker`, show thumbnail previews, allow removing a staged (not-yet-uploaded) attachment before save. Since the expense has no id until first saved, the picker stages files locally in memory; the caller uploads them only after the expense insert succeeds. The widget itself takes no dependency on "expense" — any future feature can drop it in.
- Delete action (edit mode only) — trash icon in the AppBar, `AlertDialog` confirmation (mirrors the booking wizard's delete confirmation: `Cancel` / danger-styled `Delete`, pop `true` on confirm), then soft-deletes (`is_active = false`).

### 5.3 Expense Categories — `/settings/expense-categories` (owner only)

Follow the `BookingTypeConfigScreen` template exactly: inline expand-in-place edit (shared `_editingId` / `_editController` state), `SettingsAddRow` for adding new categories, soft-delete/reactivate via opacity-45%-when-inactive, all through new `SettingsCubit` methods (`addExpenseCategory`, `updateExpenseCategory`, `setExpenseCategoryActive`) that call `_reloadAfterWrite()` (`ConfigCubit.reload()` + local `loadAll()`) — same as every other settings entity.

---

## 6. State Management

- **`ExpenseCategory` model** — `lib/shared/models/`, following the `BookingType` convention (`Equatable`, `fromJson`, plain fields; no `toJson`/`copyWith` needed since writes go through repository params).
- **`Expense` model** — richer entity (needs `toJson`/`copyWith` given multi-field edits), under `lib/shared/models/`.
- **`Attachment` model** — generic, `lib/shared/models/attachment.dart` (fields: `id`, `propertyId`, `filePath`, `fileName`, `contentType`, `uploadedAt`, `isActive`). Lives in `shared/`, not `features/expenses/`, precisely because it's meant to be reused.
- **`AttachmentRepository`** — generic, `lib/shared/` (e.g. `lib/shared/repositories/attachment_repository.dart`): `uploadAttachment(propertyId, subfolder, file)` (uploads to Storage + inserts the `attachments` row, returns the created `Attachment`), `deleteAttachment(id)` (soft-delete). Knows nothing about expenses or any other owning feature.
- **`ExpenseRepository`** owns the thin `expense_attachments` join-table code: after `AttachmentRepository.uploadAttachment(...)` returns an `Attachment`, `ExpenseRepository` inserts the `(expense_id, attachment_id)` row. Fetching an expense with its attachments uses the embedded select `expenses?select=*,expense_attachments(attachments(*))`. A future feature needing attachments writes its own equally-thin join-table glue in its own repository, while still calling the shared `AttachmentRepository` for the actual upload/delete.
- **`ConfigCubit`** gains `List<ExpenseCategory> expenseCategories` in `ConfigLoaded`, fetched active-only in the existing `Future.wait` in `ConfigRepository`/`ConfigCubit.loadConfig()` — no separate cubit for categories, matching the existing single-source-of-truth pattern.
- **New `ExpenseCubit` + `ExpenseRepository`** (`lib/features/expenses/`) — list/filter/add/edit/soft-delete expenses. Attachment upload/fetch/delete is delegated to the shared `AttachmentRepository`, not reimplemented locally.
- **`SettingsCubit`** gains the three expense-category CRUD methods described in §5.3.

---

## 7. Navigation

- `lib/app.dart`: add `/expenses` inside the existing `ShellRoute` (unguarded, both roles), and `/settings/expense-categories` nested under the existing owner-guarded `/settings/*` prefix.
- `HomeShell._indexFromLocation` / `_onTap`: add the new tab index to both the owner and staff branches, plus a new `BottomNavigationBarItem`.

---

## 8. Out of Scope for This Phase

- Dashboard/Reports integration (net revenue, expense breakdowns in the Owner Dashboard) — deliberate follow-up.
- Per-staff attribution / "created by" tracking (app has no individual staff identity today — PINs are role-tagged only).
- Approval workflows, budgets, or recurring expenses.

---

## 9. Reference — Existing Patterns to Reuse

| Concern | Pattern to follow | Reference |
|---|---|---|
| Config CRUD (categories) | Inline expand-in-place edit, `SettingsCubit`, `_reloadAfterWrite()` | `lib/features/settings/` (e.g. `booking_type_config_screen.dart`) |
| Active-config source of truth | `ConfigCubit` / `ConfigRepository`, active-only fetch | `lib/features/config/` |
| Model shape | `Equatable`, `fromJson`, plain final fields | `lib/shared/models/booking_type.dart` |
| Date + category filters | Period picker + `DraggableScrollableSheet` filter sheet | `lib/features/reports/` |
| Property scoping | Every query/insert scoped by `AppConstants.propertyId` | `lib/core/constants.dart` |
| FAB pattern | Expandable FAB with animated sub-options | `lib/features/daily/bookings_screen.dart` |
| Delete confirmation | `AlertDialog`, danger-styled delete button, pop `true` | `lib/features/booking/wizard/booking_wizard_screen.dart` |
| Role gating | Route `redirect` check against `UserRole.owner` | `lib/app.dart` |
| Form widgets | `AppTextField`, `AppDropdownField`, `AppDatePicker`, `AppDateRangePicker` | `lib/shared/widgets/` |
