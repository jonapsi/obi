Obi

Plataforma web de agenda y expediente clínico para profesionales de la salud mental. Cliente piloto: IJPCC, clínica que forma psicólogos (terapeutas, practicantes bajo supervisión y recepción). También es el proyecto de prácticas profesionales del autor.

Monorepo: backend/ (Django 5.2 + DRF 3.16, Python 3.13), frontend/ (React + TypeScript con Vite), docs/ (esquema, brief y ADR). Toda la documentación, los comentarios y los mensajes de commit van en español.

Fuentes de verdad
docs/schema.sql es el esquema de referencia (ADR-0001). Todo cambio de esquema se hace ahí primero; los modelos y migraciones de Django lo siguen. Léelo antes de escribir o cambiar un modelo.
docs/adr/ registra las decisiones. No contradigas un ADR aceptado: si una decisión cambia, propón un ADR nuevo que lo reemplace.
docs/brief.md describe el producto y los usuarios.
Comandos

Desde backend/, con el entorno activado (source .venv/bin/activate):

Migrar: python manage.py migrate --database=owner (siempre con --database=owner; obi_app no puede crear tablas)
Crear migraciones: python manage.py makemigrations <app>
Tests: python manage.py test --settings=config.settings.test
Lint y formato: pre-commit run --all-files (ruff, línea de 100)

Postgres corre en Docker: docker compose up -d desde la raíz. docker compose down -v borra la base y vuelve a crear los roles.

Reglas del modelo de datos
Cada modelo conserva el nombre de tabla y de columnas de docs/schema.sql (db_table, y ForeignKey nombrados para que la columna coincida).
Enums: TextChoices + CheckConstraint con __in=Enum.values, nunca ENUM nativo.
Todas las relaciones usan on_delete=models.PROTECT. Nunca se borra físicamente: borrado lógico con deleted_at o status (NOM-004, retención mínima de 5 años).
Las llaves foráneas compuestas (clinic_id, x_id) se agregan con RunSQL en una migración aparte, DEFERRABLE INITIALLY IMMEDIATE. Requieren la restricción única (clinic, id) en la tabla referenciada.
Relaciones entre apps con cadena ("clinics.ClinicMember"), nunca importando el modelo.
audit es una app hoja: las demás apps solo llaman a audit.services.log_event.
Orden de dependencias: core → accounts → clinics → patients → scheduling → clinical; attachments depende de clinics y patients.
Las reglas de docs/schema.sql escritas como comentario y no como restricción se validan en la capa de servicios.
Seguridad y privacidad
Toda consulta de datos clínicos filtra por la clínica de la membresía activa (ADR-0004).
is_admin no da acceso clínico. Un terapeuta solo ve a sus pacientes asignados. Recepción no ve notas clínicas.
audit_log es de solo inserción para obi_app.
Nunca uses datos reales de pacientes en tests, fixtures, ejemplos ni capturas: solo datos sintéticos.
Nunca imprimas ni serialices password_hash ni secretos MFA.
Estado actual (actualizar al cerrar cada etapa)
Hecho: infraestructura (Docker, roles, settings), core, accounts (Account, AccountCredential, backend de autenticación), 10 ADR.
Siguiente: OneTimeToken y tests de accounts; después clinics → patients → scheduling → clinical.
Fecha clave: demo de agenda y expediente a finales de enero de 2027 (entregable académico). MVP a finales de marzo.
Fuera del alcance del demo: attachments, audit, recordatorios por WhatsApp (app messaging, ver ADR-0011).
Forma de trabajo
Antes de cambiar código, explica el plan en pocas líneas y espera confirmación si el cambio toca el esquema o varias apps.
Un cambio por commit, con tests cuando haya lógica. Corre tests y ruff antes de proponer un commit.
Si algo del código contradice docs/schema.sql o un ADR, avísame en vez de elegir uno.