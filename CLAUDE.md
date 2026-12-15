# Obi

Web platform for scheduling and clinical records for mental health professionals. Pilot client: IJPCC, a clinic that trains psychologists (therapists, supervised trainees and front desk). It is also the author's professional internship project.

Monorepo: `backend/` (Django 5.2 + DRF 3.16, Python 3.13), `frontend/` (React + TypeScript with Vite), `docs/` (schema, brief and ADRs).

## Language

- Write all new documentation, code comments and commit messages in English.
- Existing Spanish files are translated whole the first time they get any edit beyond a typo fix. Never mix languages within a file. The translation goes in its own commit, before the functional change. Translating an accepted ADR must not change its content.
- New identifiers (models, fields, functions, enum values) are in English.
- Keep in Spanish: user-facing text (UI, error messages, WhatsApp templates) and existing identifiers and enum values (e.g. `pasante`).
- Keep Mexican legal and domain terms as they are (NOM-004, LFPDPPP, aviso de privacidad, cédula profesional), with a short English gloss on first use.

## Sources of truth

- `docs/schema.sql` is the reference schema (ADR-0001). Every schema change is made there first; Django models and migrations follow it. Read it before writing or changing a model.
- `docs/adr/` records the decisions. Do not contradict an accepted ADR: if a decision changes, propose a new ADR that supersedes it. When adding an ADR, add it to the table in `docs/adr/README.md`.
- `docs/brief.md` describes the product and its users.

## Commands

Postgres runs in Docker: `docker compose up -d` from the repo root. `docker compose down -v` deletes the database and recreates the roles. Variables come from `.env` (a copy of `.env.example`); never commit `.env`.

From `backend/`, with the environment activated (`source .venv/bin/activate`):

- Migrate: `python manage.py migrate --database=owner` (always with `--database=owner`; `obi_app` cannot create tables)
- Make migrations: `python manage.py makemigrations <app>`
- Tests: `python manage.py test --settings=config.settings.test`
- Tests for one app: `python manage.py test <app> --settings=config.settings.test`
- Lint and format: `pre-commit run --all-files` (ruff, line length 100)

From `frontend/`:

- Dev server: `npm run dev` (http://localhost:5173; `/api` is proxied to Django on port 8000)
- Type check and build: `npm run build` (runs `tsc -b`)
- Lint: `npm run lint` (oxlint; not in pre-commit, run it by hand)

## Data model rules

- Every model keeps the table and column names from `docs/schema.sql` (`db_table`, and `ForeignKey` fields named so the column matches).
- Models inherit from `core.models.UUIDModel` (uuid id) and `core.models.TimeStampedModel` (`created_at`/`updated_at`) when the table has those columns.
- Enums: `TextChoices` + `CheckConstraint` with `__in=Enum.values`, never a native ENUM.
- All relations use `on_delete=models.PROTECT`. Nothing is ever physically deleted: soft delete with `deleted_at` or `status` (NOM-004, the Mexican clinical records standard: minimum 5-year retention).
- Composite foreign keys `(clinic_id, x_id)` are added with `RunSQL` in a separate migration, `DEFERRABLE INITIALLY IMMEDIATE`. They require the unique constraint `(clinic, id)` on the referenced table.
- Cross-app relations use a string (`"clinics.ClinicMember"`), never an imported model.
- Dependency order: core → accounts → clinics → patients → scheduling → clinical. `attachments` depends on clinics and patients; `messaging` (ADR-0011) depends on clinics, patients and scheduling.
  - Only exception: `OneTimeToken` (in accounts) points to `clinics.ClinicMember` with a string reference; it goes in `accounts/0002`, which depends on `clinics/0001`. `accounts/0001` must never depend on clinics.
- `audit` is a leaf app: other apps only call `audit.services.log_event`.
- Business logic lives in `<app>/services.py`. Rules in `docs/schema.sql` written as comments rather than constraints are validated there.

## Security and privacy

- Every query on clinical data filters by the clinic of the active membership (ADR-0004).
- `is_admin` grants no clinical access. A therapist only sees their assigned patients. Front desk does not see clinical notes.
- `audit_log` is insert-only for `obi_app`. Tests run as `obi_owner` (`config/settings/test.py`), so they do not exercise `obi_app` permissions: no test may assume those permissions are enforced.
- Never use real patient data in tests, fixtures, examples or screenshots: synthetic data only.
- Never print or serialize `password_hash` or MFA secrets.

## Current status

Update this section in the same commit that closes each stage.

- Done: infrastructure (Docker, roles, settings), core, accounts (Account, AccountCredential, authentication backend), ADR-0001 to ADR-0011.
- Next: accounts tests; clinics (Clinic, ClinicMember, Supervision); audit (AuditLog, `log_event`, `audit/0002_restrict_obi_app`); then OneTimeToken in `accounts/0002`; then patients → scheduling → clinical.
- Key date: scheduling and clinical records demo at the end of January 2027 (academic deliverable). MVP at the end of March.
- Out of scope for the demo: attachments, browsing the audit log in the UI, and WhatsApp reminders (`messaging` app, see ADR-0011). `audit.services.log_event` does write to `audit_log` from the demo on.

## How to work

- Before changing code, explain the plan in a few lines and wait for confirmation if the change touches the schema or several apps.
- One change per commit, with tests when there is logic. Before proposing a commit, run the tests and ruff; if you touched the frontend, also `npm run build` and `npm run lint`.
- Commit messages: imperative mood, with a conventional prefix (`feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `chore:`).
- If something in the code contradicts `docs/schema.sql` or an ADR, tell me instead of picking one.
