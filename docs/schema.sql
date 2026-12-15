-- Extensiones necesarias
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- Tipos ENUM
CREATE TYPE "account_status" AS ENUM (
  'pending_verification',
  'active',
  'suspended',
  'deactivated'
);

CREATE TYPE "clinic_type" AS ENUM (
  'institutional',
  'private_practice'
);

CREATE TYPE "clinic_status" AS ENUM (
  'active',
  'suspended',
  'closed'
);

CREATE TYPE "membership_status" AS ENUM (
  'invited',
  'active',
  'suspended',
  'revoked'
);

CREATE TYPE "appointment_status" AS ENUM (
  'scheduled',
  'attended',
  'no_show',
  'cancelled'
);

CREATE TYPE "clinical_document_type" AS ENUM (
  'clinical_history',
  'case_formulation',
  'session_note'
);

CREATE TYPE "trainee_level" AS ENUM (
  'student',
  'pasante',
  'graduate'
);

CREATE TYPE "token_purpose" AS ENUM (
  'invitation',
  'email_verification',
  'password_reset'
);

CREATE TYPE "patient_file_kind" AS ENUM (
  'clinical_record',
  'supervision_feedback'
);

-- Recordatorios por WhatsApp (opción A: la API solo envía recordatorios y
-- respuestas automáticas; recepción conversa desde WhatsApp Business)
CREATE TYPE "appointment_action_channel" AS ENUM (
  'staff',
  'patient_whatsapp'
);

CREATE TYPE "message_channel" AS ENUM (
  'whatsapp'
);

CREATE TYPE "message_direction" AS ENUM (
  'outbound',
  'inbound'
);

CREATE TYPE "message_purpose" AS ENUM (
  'appointment_reminder',
  'appointment_notice',
  'acknowledgement'
);

CREATE TYPE "message_status" AS ENUM (
  'queued',
  'sent',
  'delivered',
  'read',
  'failed',
  'received'
);

CREATE TYPE "patient_intent" AS ENUM (
  'confirm',
  'reschedule',
  'cancel',
  'opt_out',
  'free_text',
  'unknown'
);

CREATE TYPE "member_notification_kind" AS ENUM (
  'appointment_confirmed',
  'appointment_cancelled',
  'reschedule_requested'
);

-- Tablas Principales
CREATE TABLE "accounts" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "first_name" varchar(100) NOT NULL,
  "last_name" varchar(100) NOT NULL,
  "email" varchar(254) NOT NULL,
  "email_verified_at" timestamptz,
  "phone_number" varchar(20),
  "phone_verified_at" timestamptz,
  "professional_license" varchar(20),
  "status" account_status NOT NULL DEFAULT 'pending_verification',
  "privacy_notice_version" varchar(20),
  "privacy_notice_accepted_at" timestamptz,
  "last_login_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "account_credentials" (
  "account_id" uuid PRIMARY KEY,
  "password_hash" varchar(255) NOT NULL,
  "password_changed_at" timestamptz NOT NULL DEFAULT (now()),
  "mfa_totp_secret_encrypted" bytea,
  "mfa_enabled_at" timestamptz,
  "failed_login_attempts" smallint NOT NULL DEFAULT 0,
  "locked_until" timestamptz,
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "clinics" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "display_name" varchar(150) NOT NULL,
  "legal_name" varchar(200),
  "type" clinic_type NOT NULL,
  "status" clinic_status NOT NULL DEFAULT 'active',
  "address_line" varchar(255),
  "city" varchar(100),
  "state" varchar(100),
  "postal_code" varchar(10),
  "country" char(2) NOT NULL DEFAULT 'MX',
  "timezone" varchar(64) NOT NULL DEFAULT 'America/Mexico_City',
  "session_timeout_minutes" smallint NOT NULL DEFAULT 15,
  "require_mfa" boolean NOT NULL DEFAULT true,
  "record_retention_years" smallint NOT NULL DEFAULT 5,
  "note_due_hours" smallint NOT NULL DEFAULT 48,
  "review_due_hours" smallint NOT NULL DEFAULT 72,
  "whatsapp_reminders_enabled" boolean NOT NULL DEFAULT false,
  "reminder_lead_hours" smallint NOT NULL DEFAULT 24,
  "whatsapp_contact_number" varchar(20),
  "created_by_account_id" uuid NOT NULL,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "clinic_members" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "account_id" uuid NOT NULL,
  "clinic_id" uuid NOT NULL,
  "is_admin" boolean NOT NULL DEFAULT false,
  "is_therapist" boolean NOT NULL DEFAULT false,
  "is_receptionist" boolean NOT NULL DEFAULT false,
  "is_trainee" boolean NOT NULL DEFAULT false,
  "is_supervisor" boolean NOT NULL DEFAULT false,
  "status" membership_status NOT NULL DEFAULT 'invited',
  "invited_by_member_id" uuid,
  "invited_at" timestamptz,
  "joined_at" timestamptz,
  "confidentiality_accepted_at" timestamptz,
  "revoked_at" timestamptz,
  "revoked_by_member_id" uuid,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "supervisions" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "clinic_id" uuid NOT NULL,
  "trainee_member_id" uuid NOT NULL,
  "supervisor_member_id" uuid NOT NULL,
  "trainee_level" trainee_level NOT NULL,
  "academic_institution" varchar(200),
  "program_name" varchar(150),
  "starts_on" date NOT NULL,
  "ends_on" date,
  "ended_at" timestamptz,
  "ended_by_member_id" uuid,
  "created_by_member_id" uuid NOT NULL,
  "created_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "audit_log" (
  "id" BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  "occurred_at" timestamptz NOT NULL DEFAULT (now()),
  "actor_account_id" uuid,
  "actor_member_id" uuid,
  "clinic_id" uuid,
  "action" varchar(50) NOT NULL,
  "entity_type" varchar(50) NOT NULL,
  "entity_id" uuid,
  "ip_address" inet,
  "user_agent" text
);

CREATE TABLE "patients" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "clinic_id" uuid NOT NULL,
  "first_name" varchar(100) NOT NULL,
  "last_name" varchar(100) NOT NULL,
  "date_of_birth" date,
  "contact_number" varchar(20),
  "privacy_notice_version" varchar(20),
  "privacy_consent_at" timestamptz,
  "trainee_consent_at" timestamptz,
  "whatsapp_number" varchar(20),
  "whatsapp_opt_in_at" timestamptz,
  "whatsapp_opt_out_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "patient_assignments" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "clinic_id" uuid NOT NULL,
  "patient_id" uuid NOT NULL,
  "therapist_member_id" uuid NOT NULL,
  "assigned_at" timestamptz NOT NULL DEFAULT (now()),
  "assigned_by_member_id" uuid NOT NULL,
  "unassigned_at" timestamptz,
  "unassigned_by_member_id" uuid
);

CREATE TABLE "appointments" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "clinic_id" uuid NOT NULL,
  "patient_id" uuid NOT NULL,
  "therapist_member_id" uuid NOT NULL,
  "starts_at" timestamptz NOT NULL,
  "ends_at" timestamptz NOT NULL,
  "status" appointment_status NOT NULL DEFAULT 'scheduled',
  "attendance_marked_at" timestamptz,
  "attendance_marked_by_member_id" uuid,
  "confirmed_at" timestamptz,
  "confirmed_via" appointment_action_channel,
  "confirmed_by_member_id" uuid,
  "cancelled_at" timestamptz,
  "cancelled_via" appointment_action_channel,
  "cancelled_by_member_id" uuid,
  "reschedule_requested_at" timestamptz,
  "reschedule_resolved_at" timestamptz,
  "reschedule_resolved_by_member_id" uuid,
  "rescheduled_from_appointment_id" uuid,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "clinical_documents" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "clinic_id" uuid NOT NULL,
  "patient_id" uuid NOT NULL,
  "document_type" clinical_document_type NOT NULL,
  "appointment_id" uuid,
  "author_member_id" uuid NOT NULL,
  "title" varchar(150),
  "schema_version" smallint NOT NULL DEFAULT 1,
  "content_blocks" jsonb NOT NULL,
  "amends_document_id" uuid,
  "supersedes_document_id" uuid,
  "finalized_at" timestamptz,
  "content_hash" bytea,
  "submitted_at" timestamptz,
  "supervisor_member_id" uuid,
  "author_full_name" varchar(201),
  "author_trainee_level" trainee_level,
  "responsible_full_name" varchar(201),
  "responsible_license" varchar(20),
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "patient_files" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "clinic_id" uuid NOT NULL,
  "patient_id" uuid NOT NULL,
  "author_member_id" uuid NOT NULL,
  "kind" patient_file_kind NOT NULL DEFAULT 'clinical_record',
  "file_name" varchar(255) NOT NULL,
  "mime_type" varchar(100) NOT NULL,
  "size_bytes" bigint NOT NULL,
  "storage_path" varchar(500) NOT NULL,
  "file_hash" bytea NOT NULL,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "deleted_at" timestamptz
);

CREATE TABLE "one_time_tokens" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "purpose" token_purpose NOT NULL,
  "token_hash" varchar(255) NOT NULL,
  "account_id" uuid,
  "member_id" uuid,
  "expires_at" timestamptz NOT NULL,
  "used_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "patient_messages" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "clinic_id" uuid NOT NULL,
  "patient_id" uuid NOT NULL,
  "appointment_id" uuid,
  "channel" message_channel NOT NULL DEFAULT 'whatsapp',
  "direction" message_direction NOT NULL,
  "purpose" message_purpose,
  "template_name" varchar(100),
  "template_language" varchar(10),
  "phone_number" varchar(20) NOT NULL,
  "provider_message_id" varchar(128),
  "context_provider_message_id" varchar(128),
  "status" message_status NOT NULL,
  "patient_intent" patient_intent,
  "error_code" integer,
  "error_detail" varchar(255),
  "sent_at" timestamptz,
  "delivered_at" timestamptz,
  "read_at" timestamptz,
  "failed_at" timestamptz,
  "received_at" timestamptz,
  "processed_at" timestamptz,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "updated_at" timestamptz NOT NULL DEFAULT (now())
);

CREATE TABLE "member_notifications" (
  "id" uuid PRIMARY KEY DEFAULT (gen_random_uuid()),
  "clinic_id" uuid NOT NULL,
  "recipient_member_id" uuid NOT NULL,
  "appointment_id" uuid NOT NULL,
  "kind" member_notification_kind NOT NULL,
  "source_message_id" uuid,
  "created_at" timestamptz NOT NULL DEFAULT (now()),
  "read_at" timestamptz
);

-- Índices B-Tree
CREATE UNIQUE INDEX ON "accounts" (lower("email")) WHERE "deleted_at" IS NULL;
CREATE UNIQUE INDEX ON "accounts" ("phone_number") WHERE "phone_number" IS NOT NULL AND "deleted_at" IS NULL;
CREATE UNIQUE INDEX ON "clinic_members" ("account_id", "clinic_id");
CREATE UNIQUE INDEX ON "clinic_members" ("clinic_id", "id");
CREATE INDEX ON "audit_log" ("clinic_id", "occurred_at");
CREATE INDEX ON "audit_log" ("entity_type", "entity_id");
CREATE UNIQUE INDEX ON "patients" ("clinic_id", "id");
CREATE INDEX ON "patients" ("clinic_id", "last_name", "first_name");
CREATE UNIQUE INDEX ON "patient_assignments" ("patient_id", "therapist_member_id") WHERE "unassigned_at" IS NULL;
CREATE INDEX ON "patient_assignments" ("therapist_member_id");
CREATE UNIQUE INDEX ON "appointments" ("clinic_id", "id");
CREATE INDEX ON "appointments" ("clinic_id", "therapist_member_id", "ends_at");
CREATE UNIQUE INDEX ON "clinical_documents" ("appointment_id");
CREATE INDEX ON "clinical_documents" ("clinic_id", "patient_id", "document_type", "created_at");
CREATE INDEX ON "clinical_documents" ("amends_document_id");
CREATE INDEX ON "clinical_documents" ("supervisor_member_id", "submitted_at") WHERE "submitted_at" IS NOT NULL AND "finalized_at" IS NULL;
CREATE UNIQUE INDEX ON "supervisions" ("trainee_member_id") WHERE "ended_at" IS NULL;
CREATE INDEX ON "supervisions" ("supervisor_member_id") WHERE "ended_at" IS NULL;
CREATE UNIQUE INDEX ON "clinical_documents" ("supersedes_document_id");
CREATE INDEX ON "patient_files" ("clinic_id", "patient_id", "kind") WHERE "deleted_at" IS NULL;
CREATE UNIQUE INDEX ON "one_time_tokens" ("token_hash");
CREATE INDEX ON "patients" ("whatsapp_number") WHERE "whatsapp_number" IS NOT NULL AND "deleted_at" IS NULL;
CREATE UNIQUE INDEX ON "appointments" ("rescheduled_from_appointment_id");
CREATE INDEX ON "appointments" ("clinic_id", "reschedule_requested_at") WHERE "reschedule_requested_at" IS NOT NULL AND "reschedule_resolved_at" IS NULL;
CREATE UNIQUE INDEX ON "patient_messages" ("clinic_id", "id");
CREATE UNIQUE INDEX ON "patient_messages" ("provider_message_id") WHERE "provider_message_id" IS NOT NULL;
CREATE UNIQUE INDEX ON "patient_messages" ("appointment_id") WHERE "direction" = 'outbound' AND "purpose" = 'appointment_reminder' AND "status" <> 'failed';
CREATE INDEX ON "patient_messages" ("context_provider_message_id") WHERE "context_provider_message_id" IS NOT NULL;
CREATE INDEX ON "patient_messages" ("clinic_id", "patient_id", "created_at");
CREATE UNIQUE INDEX ON "member_notifications" ("recipient_member_id", "source_message_id") WHERE "source_message_id" IS NOT NULL;
CREATE INDEX ON "member_notifications" ("recipient_member_id", "created_at") WHERE "read_at" IS NULL;

-- Llaves Foráneas (Nuevas y Existentes)
ALTER TABLE "account_credentials" ADD FOREIGN KEY ("account_id") REFERENCES "accounts" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinics" ADD FOREIGN KEY ("created_by_account_id") REFERENCES "accounts" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinic_members" ADD FOREIGN KEY ("account_id") REFERENCES "accounts" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinic_members" ADD FOREIGN KEY ("clinic_id") REFERENCES "clinics" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinic_members" ADD FOREIGN KEY ("invited_by_member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinic_members" ADD FOREIGN KEY ("revoked_by_member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "audit_log" ADD FOREIGN KEY ("actor_account_id") REFERENCES "accounts" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "audit_log" ADD FOREIGN KEY ("actor_member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "audit_log" ADD FOREIGN KEY ("clinic_id") REFERENCES "clinics" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patients" ADD FOREIGN KEY ("clinic_id") REFERENCES "clinics" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_assignments" ADD FOREIGN KEY ("assigned_by_member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_assignments" ADD FOREIGN KEY ("unassigned_by_member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_assignments" ADD FOREIGN KEY ("clinic_id", "patient_id") REFERENCES "patients" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_assignments" ADD FOREIGN KEY ("clinic_id", "therapist_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "appointments" ADD FOREIGN KEY ("attendance_marked_by_member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "appointments" ADD FOREIGN KEY ("clinic_id", "patient_id") REFERENCES "patients" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "appointments" ADD FOREIGN KEY ("clinic_id", "therapist_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinical_documents" ADD FOREIGN KEY ("amends_document_id") REFERENCES "clinical_documents" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinical_documents" ADD FOREIGN KEY ("supersedes_document_id") REFERENCES "clinical_documents" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinical_documents" ADD FOREIGN KEY ("clinic_id", "patient_id") REFERENCES "patients" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinical_documents" ADD FOREIGN KEY ("clinic_id", "author_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinical_documents" ADD FOREIGN KEY ("clinic_id", "appointment_id") REFERENCES "appointments" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "supervisions" ADD FOREIGN KEY ("clinic_id") REFERENCES "clinics" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "supervisions" ADD FOREIGN KEY ("clinic_id", "trainee_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "supervisions" ADD FOREIGN KEY ("clinic_id", "supervisor_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "supervisions" ADD FOREIGN KEY ("ended_by_member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "supervisions" ADD FOREIGN KEY ("created_by_member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "clinical_documents" ADD FOREIGN KEY ("clinic_id", "supervisor_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_files" ADD FOREIGN KEY ("clinic_id", "patient_id") REFERENCES "patients" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_files" ADD FOREIGN KEY ("clinic_id", "author_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "one_time_tokens" ADD FOREIGN KEY ("account_id") REFERENCES "accounts" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "one_time_tokens" ADD FOREIGN KEY ("member_id") REFERENCES "clinic_members" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "appointments" ADD FOREIGN KEY ("clinic_id", "confirmed_by_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "appointments" ADD FOREIGN KEY ("clinic_id", "cancelled_by_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "appointments" ADD FOREIGN KEY ("clinic_id", "reschedule_resolved_by_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "appointments" ADD FOREIGN KEY ("clinic_id", "rescheduled_from_appointment_id") REFERENCES "appointments" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_messages" ADD FOREIGN KEY ("clinic_id") REFERENCES "clinics" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_messages" ADD FOREIGN KEY ("clinic_id", "patient_id") REFERENCES "patients" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "patient_messages" ADD FOREIGN KEY ("clinic_id", "appointment_id") REFERENCES "appointments" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "member_notifications" ADD FOREIGN KEY ("clinic_id") REFERENCES "clinics" ("id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "member_notifications" ADD FOREIGN KEY ("clinic_id", "recipient_member_id") REFERENCES "clinic_members" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "member_notifications" ADD FOREIGN KEY ("clinic_id", "appointment_id") REFERENCES "appointments" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;
ALTER TABLE "member_notifications" ADD FOREIGN KEY ("clinic_id", "source_message_id") REFERENCES "patient_messages" ("clinic_id", "id") DEFERRABLE INITIALLY IMMEDIATE;

-- Restricciones CHECK
ALTER TABLE "clinics" ADD CONSTRAINT "clinics_record_retention_min" CHECK (record_retention_years >= 5);
ALTER TABLE "clinics" ADD CONSTRAINT "clinics_note_due_hours_range" CHECK (note_due_hours BETWEEN 1 AND 168);
ALTER TABLE "clinics" ADD CONSTRAINT "clinics_review_due_hours_range" CHECK (review_due_hours BETWEEN 1 AND 168);
ALTER TABLE "clinic_members" ADD CONSTRAINT "clinic_members_trainee_requires_therapist" CHECK (NOT is_trainee OR is_therapist);
ALTER TABLE "clinic_members" ADD CONSTRAINT "clinic_members_supervisor_requires_therapist" CHECK (NOT is_supervisor OR is_therapist);
ALTER TABLE "clinic_members" ADD CONSTRAINT "clinic_members_trainee_cannot_supervise" CHECK (NOT (is_trainee AND is_supervisor));
ALTER TABLE "clinic_members" ADD CONSTRAINT "clinic_members_revoked_by_status" CHECK (revoked_by_member_id IS NULL OR status = 'revoked');
ALTER TABLE "supervisions" ADD CONSTRAINT "supervisions_distinct_members" CHECK (trainee_member_id <> supervisor_member_id);
ALTER TABLE "supervisions" ADD CONSTRAINT "supervisions_ended_by_only_if_ended" CHECK (ended_at IS NOT NULL OR ended_by_member_id IS NULL);
ALTER TABLE "patient_assignments" ADD CONSTRAINT "patient_assignments_unassigned_by_date" CHECK (unassigned_by_member_id IS NULL OR unassigned_at IS NOT NULL);
ALTER TABLE "appointments" ADD CONSTRAINT "appointments_ends_after_starts" CHECK (ends_at > starts_at);
ALTER TABLE "clinical_documents" ADD CONSTRAINT "clinical_documents_supervisor_set_on_submit" CHECK ((submitted_at IS NULL) = (supervisor_member_id IS NULL));
ALTER TABLE "clinical_documents" ADD CONSTRAINT "clinical_documents_level_only_if_supervised" CHECK ((author_trainee_level IS NULL) = (supervisor_member_id IS NULL));
ALTER TABLE "clinical_documents" ADD CONSTRAINT "clinical_documents_finalized_has_snapshot" CHECK (finalized_at IS NULL OR (author_full_name IS NOT NULL AND responsible_full_name IS NOT NULL AND responsible_license IS NOT NULL));
ALTER TABLE "patient_files" ADD CONSTRAINT "patient_files_size_positive" CHECK (size_bytes > 0);
ALTER TABLE "one_time_tokens" ADD CONSTRAINT "one_time_tokens_target_check" CHECK ((account_id IS NOT NULL AND member_id IS NULL) OR (account_id IS NULL AND member_id IS NOT NULL));
ALTER TABLE "one_time_tokens" ADD CONSTRAINT "one_time_tokens_invitation_targets_member" CHECK ((purpose = 'invitation') = (member_id IS NOT NULL));
ALTER TABLE "one_time_tokens" ADD CONSTRAINT "one_time_tokens_expires_after_created" CHECK (expires_at > created_at);
ALTER TABLE "clinics" ADD CONSTRAINT "clinics_reminder_lead_hours_range" CHECK (reminder_lead_hours BETWEEN 1 AND 168);
ALTER TABLE "patients" ADD CONSTRAINT "patients_opt_in_requires_number" CHECK (whatsapp_opt_in_at IS NULL OR whatsapp_number IS NOT NULL);
ALTER TABLE "appointments" ADD CONSTRAINT "appointments_confirmed_consistent" CHECK ((confirmed_at IS NULL) = (confirmed_via IS NULL));
ALTER TABLE "appointments" ADD CONSTRAINT "appointments_confirmed_by_iff_staff" CHECK ((confirmed_by_member_id IS NOT NULL) = COALESCE(confirmed_via = 'staff', false));
ALTER TABLE "appointments" ADD CONSTRAINT "appointments_cancelled_consistent" CHECK ((status = 'cancelled') = (cancelled_at IS NOT NULL) AND (cancelled_at IS NULL) = (cancelled_via IS NULL));
ALTER TABLE "appointments" ADD CONSTRAINT "appointments_cancelled_by_iff_staff" CHECK ((cancelled_by_member_id IS NOT NULL) = COALESCE(cancelled_via = 'staff', false));
ALTER TABLE "appointments" ADD CONSTRAINT "appointments_reschedule_resolved_after_request" CHECK (reschedule_resolved_at IS NULL OR reschedule_requested_at IS NOT NULL);
ALTER TABLE "appointments" ADD CONSTRAINT "appointments_reschedule_resolved_by_consistent" CHECK ((reschedule_resolved_at IS NULL) = (reschedule_resolved_by_member_id IS NULL));
ALTER TABLE "appointments" ADD CONSTRAINT "appointments_not_rescheduled_from_self" CHECK (rescheduled_from_appointment_id IS NULL OR rescheduled_from_appointment_id <> id);
ALTER TABLE "patient_messages" ADD CONSTRAINT "patient_messages_outbound_shape" CHECK (direction <> 'outbound' OR (purpose IS NOT NULL AND patient_intent IS NULL AND received_at IS NULL AND status <> 'received'));
ALTER TABLE "patient_messages" ADD CONSTRAINT "patient_messages_inbound_shape" CHECK (direction <> 'inbound' OR (purpose IS NULL AND template_name IS NULL AND status = 'received' AND received_at IS NOT NULL AND patient_intent IS NOT NULL AND provider_message_id IS NOT NULL));
ALTER TABLE "patient_messages" ADD CONSTRAINT "patient_messages_template_language" CHECK ((template_name IS NULL) = (template_language IS NULL));
ALTER TABLE "patient_messages" ADD CONSTRAINT "patient_messages_reminder_has_appointment" CHECK (purpose IS DISTINCT FROM 'appointment_reminder' OR appointment_id IS NOT NULL);
ALTER TABLE "patient_messages" ADD CONSTRAINT "patient_messages_failed_has_time" CHECK ((status = 'failed') = (failed_at IS NOT NULL));
ALTER TABLE "member_notifications" ADD CONSTRAINT "member_notifications_read_after_created" CHECK (read_at IS NULL OR read_at >= created_at);

-- Restricción EXCLUDE para citas traslapadas (Requiere btree_gist)
-- Las citas canceladas no bloquean el horario.
ALTER TABLE "appointments" ADD CONSTRAINT "no_overlapping_appointments" EXCLUDE USING gist (
  "therapist_member_id" WITH =,
  tstzrange("starts_at", "ends_at") WITH &&
) WHERE ("status" <> 'cancelled');

-- Permisos de audit_log: el usuario de la app solo puede leer e insertar.
-- Se aplica solo si el rol obi_app ya existe.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'obi_app') THEN
    REVOKE ALL ON "audit_log" FROM obi_app;
    GRANT SELECT, INSERT ON "audit_log" TO obi_app;
    REVOKE ALL ON "patient_messages", "member_notifications" FROM obi_app;
    GRANT SELECT, INSERT, UPDATE ON "patient_messages", "member_notifications" TO obi_app;
  ELSE
    RAISE NOTICE 'Rol obi_app no existe: crear el rol y volver a aplicar los permisos de audit_log';
  END IF;
END
$$;

-- Comentarios Documentales
COMMENT ON TABLE "accounts" IS 'Datos de perfil. Los secretos de autenticación viven en account_credentials.';
COMMENT ON COLUMN "accounts"."email" IS 'Único entre cuentas no eliminadas, sin distinguir mayúsculas (índice parcial sobre lower(email)). Login: email__iexact.';
COMMENT ON COLUMN "accounts"."phone_number" IS 'Formato E.164. Opcional; único si existe (índice parcial en SQL).';
COMMENT ON COLUMN "accounts"."professional_license" IS 'Cédula profesional. Identifica al responsable de notas clínicas';
COMMENT ON COLUMN "accounts"."privacy_notice_version" IS 'Versión del aviso de privacidad aceptada (LFPDPPP)';
COMMENT ON COLUMN "account_credentials"."password_hash" IS 'Argon2id';
COMMENT ON COLUMN "account_credentials"."mfa_totp_secret_encrypted" IS 'Cifrado en la aplicación con llave de KMS';
COMMENT ON COLUMN "clinics"."legal_name" IS 'Razón social del responsable del tratamiento';
COMMENT ON COLUMN "clinics"."address_line" IS 'Domicilio del establecimiento, requerido en documentos del expediente';
COMMENT ON COLUMN "clinics"."session_timeout_minutes" IS 'Frontend JWT expiration reference';
COMMENT ON COLUMN "clinics"."record_retention_years" IS 'Mínimo 5 años (NOM-004)';
COMMENT ON COLUMN "clinics"."note_due_hours" IS 'Horas tras la sesión para completar la nota (1–168)';
COMMENT ON COLUMN "clinics"."review_due_hours" IS 'Horas tras el envío de un trainee para que el supervisor revise la nota (1–168)';
COMMENT ON COLUMN "clinic_members"."is_admin" IS 'Gestiona clínica y personal; NO otorga acceso clínico';
COMMENT ON COLUMN "clinic_members"."is_therapist" IS 'Acceso clínico solo a pacientes asignados';
COMMENT ON COLUMN "clinic_members"."is_receptionist" IS 'Agenda y datos administrativos; sin notas clínicas';
COMMENT ON COLUMN "clinic_members"."is_trainee" IS 'Terapeuta en formación (Psicólogo en formación). Requiere is_therapist; todo lo que escribe requiere aprobación del supervisor';
COMMENT ON COLUMN "clinic_members"."is_supervisor" IS 'Puede supervisar trainees. Requiere is_therapist y cédula (validar en la app); incompatible con is_trainee';
COMMENT ON COLUMN "clinic_members"."invited_by_member_id" IS 'Nulo para el administrador fundador';
COMMENT ON COLUMN "clinic_members"."confidentiality_accepted_at" IS 'Acuerdo de confidencialidad del personal';
COMMENT ON COLUMN "clinic_members"."revoked_by_member_id" IS 'Solo si status = revoked';
COMMENT ON TABLE "audit_log" IS 'Roles de DB: el usuario de la app (obi_app) solo tiene SELECT e INSERT; sin UPDATE, DELETE ni TRUNCATE (ver bloque DO arriba).';
COMMENT ON COLUMN "audit_log"."actor_account_id" IS 'Nulo en login fallido con email inexistente o en procesos del sistema';
COMMENT ON COLUMN "audit_log"."actor_member_id" IS 'Nulo antes de elegir clínica (login/logout)';
COMMENT ON COLUMN "audit_log"."clinic_id" IS 'Nulo en eventos de autenticación';
COMMENT ON COLUMN "audit_log"."action" IS 'e.g., READ, CREATE, UPDATE, EXPORT, LOGIN_SUCCESS, LOGIN_FAILURE';
COMMENT ON COLUMN "audit_log"."entity_type" IS 'e.g., patient, clinical_document';
COMMENT ON COLUMN "patients"."contact_number" IS 'E.164';
COMMENT ON COLUMN "patients"."privacy_notice_version" IS 'Aviso de privacidad aceptado por el paciente (LFPDPPP)';
COMMENT ON COLUMN "patients"."privacy_consent_at" IS 'Consentimiento expreso para datos sensibles de salud';
COMMENT ON COLUMN "patients"."trainee_consent_at" IS 'Consentimiento explícito para ser atendido por un terapeuta en formación (trainee)';
COMMENT ON COLUMN "patient_assignments"."therapist_member_id" IS 'Validar is_therapist y status = active al asignar';
COMMENT ON COLUMN "patient_assignments"."unassigned_by_member_id" IS 'Solo cuando se desasigna';
COMMENT ON COLUMN "appointments"."attendance_marked_at" IS 'Cuándo se marcó attended / no_show';
COMMENT ON COLUMN "appointments"."attendance_marked_by_member_id" IS 'Normalmente recepción; nulo mientras no se marque';
COMMENT ON COLUMN "clinical_documents"."appointment_id" IS 'Obligatorio en session_note principal; opcional en case_formulation; nulo en clinical_history';
COMMENT ON COLUMN "clinical_documents"."author_member_id" IS 'Edita solo con asignación activa y mientras no esté cerrado';
COMMENT ON COLUMN "clinical_documents"."title" IS 'Opcional; útil para formulaciones del caso';
COMMENT ON COLUMN "clinical_documents"."schema_version" IS 'Versión del formato de content_blocks';
COMMENT ON COLUMN "clinical_documents"."content_blocks" IS 'Bloques según el tipo; validados en la app. Protegido por cifrado en reposo; la búsqueda del servidor no opera sobre este contenido';
COMMENT ON COLUMN "clinical_documents"."amends_document_id" IS 'Adenda: corrige un documento cerrado sin reemplazarlo';
COMMENT ON COLUMN "clinical_documents"."supersedes_document_id" IS 'Nueva versión: reemplaza a un documento cerrado (historia, reformulación del caso)';
COMMENT ON COLUMN "clinical_documents"."finalized_at" IS 'Documento completado; inmutable e imprimible';
COMMENT ON COLUMN "clinical_documents"."content_hash" IS 'SHA-256 al cerrar de un payload canónico (JSON con claves ordenadas, sin espacios): content_blocks, snapshots del autor y del responsable y finalized_at; se imprime en el pie de la hoja';
COMMENT ON COLUMN "clinical_documents"."submitted_at" IS 'Enviado a aprobación por un trainee. Pendiente = submitted_at lleno y finalized_at nulo; devolver lo limpia';
COMMENT ON COLUMN "clinical_documents"."supervisor_member_id" IS 'Se fija al enviar; no se deriva de la supervisión vigente. Nulo si el autor no es trainee';
COMMENT ON COLUMN "clinical_documents"."author_full_name" IS 'Snapshot al finalizar. Se imprime como Elaboró cuando hay supervisor';
COMMENT ON COLUMN "clinical_documents"."author_trainee_level" IS 'Snapshot del nivel del trainee al enviar; nulo si no hay supervisor';
COMMENT ON COLUMN "clinical_documents"."responsible_full_name" IS 'Snapshot al finalizar: supervisor si hay supervisor_member_id, si no el autor';
COMMENT ON COLUMN "clinical_documents"."responsible_license" IS 'Snapshot de la cédula del responsable al finalizar';
COMMENT ON TABLE "patient_files" IS 'Archivos adjuntos del expediente (app attachments). El binario vive en almacenamiento externo (storage_path); file_hash es SHA-256 del contenido';
COMMENT ON COLUMN "patient_files"."kind" IS 'clinical_record: parte del expediente. supervision_feedback: sugerencias o correcciones del supervisor al trainee; solo lo sube un supervisor con supervisión vigente (validar en la app) y se muestra separado del expediente. La ven el trainee, los terapeutas con asignación activa al paciente y el supervisor';
COMMENT ON TABLE "one_time_tokens" IS 'Tokens de un solo uso. invitation apunta a member_id; email_verification y password_reset apuntan a account_id. Solo se guarda el hash';
COMMENT ON TABLE "supervisions" IS 'Relación trainee-supervisor con vigencia. Un solo supervisor activo por trainee (índice parcial)';
COMMENT ON COLUMN "supervisions"."trainee_level" IS 'student: últimos semestres; pasante: terminó créditos, sin título; graduate: egresado sin cédula';
COMMENT ON COLUMN "supervisions"."ends_on" IS 'Fin previsto del convenio académico';
COMMENT ON COLUMN "supervisions"."ended_at" IS 'Fin real; activa mientras sea nulo';
COMMENT ON COLUMN "supervisions"."ended_by_member_id" IS 'Solo cuando ended_at tiene valor';
COMMENT ON COLUMN "clinics"."whatsapp_reminders_enabled" IS 'La clínica activa los recordatorios por WhatsApp';
COMMENT ON COLUMN "clinics"."reminder_lead_hours" IS 'Horas antes de starts_at para enviar el recordatorio (1–168), en la zona horaria de la clínica';
COMMENT ON COLUMN "clinics"."whatsapp_contact_number" IS 'E.164. WhatsApp de recepción que se cita en las respuestas automáticas. Nulo si es el mismo número de la API (coexistencia)';
COMMENT ON COLUMN "patients"."whatsapp_number" IS 'E.164. Destino de los recordatorios; puede ser de un familiar (p. ej., en menores) y se trata como del paciente. Nulo: sin recordatorios, recepción confirma a mano';
COMMENT ON COLUMN "patients"."whatsapp_opt_in_at" IS 'Consentimiento expreso para recibir recordatorios por WhatsApp, capturado en el alta. Se envía si opt_in no es nulo y (opt_out es nulo u opt_out < opt_in)';
COMMENT ON COLUMN "patients"."whatsapp_opt_out_at" IS 'El paciente pidió no recibir más mensajes (desde Obi o respondiendo al mensaje). Un opt_in posterior lo anula';
COMMENT ON COLUMN "appointments"."confirmed_at" IS 'Confirmación del paciente. No cambia status: status describe el resultado (asistió, no asistió, cancelada). Confirmar de nuevo no genera aviso';
COMMENT ON COLUMN "appointments"."confirmed_by_member_id" IS 'Solo si confirmed_via = staff (p. ej., recepción confirmó por llamada)';
COMMENT ON COLUMN "appointments"."cancelled_at" IS 'Obligatorio si status = cancelled. Cancelar es final: un botón posterior del paciente no la reactiva';
COMMENT ON COLUMN "appointments"."cancelled_by_member_id" IS 'Solo si cancelled_via = staff; nulo si canceló el paciente por WhatsApp';
COMMENT ON COLUMN "appointments"."reschedule_requested_at" IS 'El paciente pidió reagendar. La cita sigue scheduled y su horario queda apartado hasta que recepción la resuelva';
COMMENT ON COLUMN "appointments"."reschedule_resolved_at" IS 'Recepción resolvió la solicitud: canceló la cita y creó la nueva (rescheduled_from_appointment_id), la canceló sin nueva fecha o el paciente conservó el horario';
COMMENT ON COLUMN "appointments"."rescheduled_from_appointment_id" IS 'Cita cancelada que esta reemplaza. Reagendar = cancelar la original + crear una nueva, que recibe su propio recordatorio';
COMMENT ON TABLE "patient_messages" IS 'Mensajes con pacientes (WhatsApp Cloud API): envíos, estados del webhook y respuestas por botón. Evita recordatorios duplicados. Sin borrado. No guarda texto libre (opción A); la opción B agrega body_text, sent_by_member_id y el propósito staff_message. Acciones del paciente en audit_log con actor nulo: WHATSAPP_CONFIRM, WHATSAPP_CANCEL, WHATSAPP_RESCHEDULE_REQUEST, WHATSAPP_OPT_OUT';
COMMENT ON COLUMN "patient_messages"."phone_number" IS 'Snapshot E.164 del número usado; el del paciente puede cambiar';
COMMENT ON COLUMN "patient_messages"."provider_message_id" IS 'wamid de Meta. Nulo mientras status = queued. Único: el webhook puede reenviar eventos';
COMMENT ON COLUMN "patient_messages"."context_provider_message_id" IS 'En entrantes: wamid del mensaje al que responde (botones). Liga la respuesta a la cita aunque el número esté en dos pacientes o clínicas';
COMMENT ON COLUMN "patient_messages"."status" IS 'Último estado conocido. Los webhooks llegan en desorden: no retroceder (read no vuelve a delivered); cada estado guarda su fecha';
COMMENT ON COLUMN "patient_messages"."processed_at" IS 'Entrantes: cuándo se aplicó la acción a la cita y se crearon los avisos. Un botón sobre una cita cancelada o pasada no cambia nada y recibe respuesta que remite a recepción';
COMMENT ON TABLE "member_notifications" IS 'Avisos en la app por respuestas de pacientes. Se crean para el terapeuta de la cita y cada recepcionista activa (regla en la app), solo si la acción cambió la cita';
COMMENT ON COLUMN "member_notifications"."source_message_id" IS 'Respuesta del paciente que originó el aviso';