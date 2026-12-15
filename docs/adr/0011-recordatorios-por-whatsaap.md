# ADR-0011: Recordatorios de citas por WhatsApp

- **Estado:** Aceptada
- **Fecha:** 2026-12

## Contexto

La clínica quiere que los pacientes reciban un recordatorio antes de cada cita y puedan confirmarla, pedir otro horario o cancelarla sin llamar a recepción. Casi todos los pacientes usan WhatsApp; si el paciente no lo usa, se registra el número de un familiar, y si tampoco hay, recepción confirma a mano.

El ADR-0009 dejaba el envío automático de mensajes para después del MVP, con una app `notifications`. Los recordatorios a pacientes necesitan ya parte de esa infraestructura: un proceso programado, un registro de envíos y el consentimiento del paciente.

Meta cobra por mensaje entregado. En México, desde el 1 de octubre de 2026, las plantillas de utilidad y los mensajes de servicio cuestan lo mismo por mensaje, y cada número tiene 1,000 mensajes de servicio gratis al mes. Para el IJPCC el costo estimado es de unos $350 MXN al mes con IVA en el peor caso realista.

## Decisión

- Obi usa la WhatsApp Business Cloud API con conexión directa a Meta, sin proveedor intermedio.
- Opción A: el número de la API solo envía recordatorios y respuestas automáticas. Recepción conversa con los pacientes desde la app WhatsApp Business de la clínica. Si el número actual de la clínica se conecta a la API por coexistencia, el paciente ve un solo número.
- El recordatorio es una plantilla de utilidad que se envía `clinics.reminder_lead_hours` antes de la cita (24 por defecto) con tres botones:
  - **Confirmar** llena `appointments.confirmed_at`.
  - **Cancelar** cambia `status` a `cancelled` y libera el horario.
  - **Reagendar** llena `appointments.reschedule_requested_at`. La cita sigue `scheduled` y conserva su horario hasta que recepción la resuelva a mano: la cancela y crea una nueva ligada con `rescheduled_from_appointment_id`, la cancela sin nueva fecha o el paciente conserva el horario.
- En los tres casos se crea un aviso en la app (`member_notifications`) para el terapeuta de la cita y para cada recepcionista activa.
- El recordatorio solo se envía si la clínica tiene `whatsapp_reminders_enabled`, el paciente tiene `whatsapp_number` y `whatsapp_opt_in_at`, y no se dio de baja después (`whatsapp_opt_out_at`). El consentimiento se captura en el alta. Un número de un familiar se trata como del paciente.
- `patient_messages` registra los mensajes enviados y recibidos, sus estados y las respuestas por botón. No guarda texto libre: si el paciente escribe, recibe una respuesta automática que lo remite a recepción y solo se registra `free_text`.
- El código vive en una app nueva, `messaging`, que depende de clinics, patients y scheduling. Cambia las citas a través del servicio de scheduling.
- Las credenciales de la API viven en la configuración del servidor mientras Obi tenga una sola clínica.

## Consecuencias

- Esquema: columnas nuevas en `clinics`, `patients` y `appointments`; tablas `patient_messages` y `member_notifications` (ver `docs/schema.sql`).
- El webhook debe ser idempotente: `provider_message_id` es único y un índice parcial permite un solo recordatorio vigente por cita. Los estados de un mensaje nunca retroceden, porque los webhooks llegan en desorden.
- Las acciones del paciente se registran en `audit_log` con actor nulo: `WHATSAPP_CONFIRM`, `WHATSAPP_CANCEL`, `WHATSAPP_RESCHEDULE_REQUEST` y `WHATSAPP_OPT_OUT`.
- Llega el ejecutor de tareas (Celery Beat o cron) previsto en el ADR-0009. Los futuros avisos automáticos al personal lo reutilizan dentro de `messaging`; ya no habrá una app `notifications`.
- El aviso de privacidad debe mencionar que Meta procesa estos mensajes. El texto de la plantilla no debe revelar el motivo de la consulta.
- Pasar a la opción B (bandeja de chat en Obi con el mismo número) solo agrega columnas a `patient_messages`: `body_text`, `sent_by_member_id` y el propósito `staff_message`.
- Para vender Obi a más clínicas, cada una con su número, hará falta una tabla `clinic_whatsapp_accounts` con tokens cifrados.
- Las tarifas de Meta cambian cada trimestre; revisar el costo antes de fijar los precios de los planes.
- Fuera del alcance del demo académico: entra al backlog del producto.