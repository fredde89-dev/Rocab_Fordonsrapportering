import { query } from '../config/db.js';
import { addHistoryEntry } from '../services/history.service.js';

const VALID_SERVICE_TYPES = new Set(['service', 'inspection', 'workshop', 'repair', 'other']);
const VALID_TRIGGER_TYPES = new Set(['date', 'kilometer', 'operating_hours']);
const VALID_SERVICE_STATUSES = new Set(['planned', 'done', 'cancelled']);

function normalizeNullableString(value) {
  if (value === null || value === undefined) return null;
  const text = value.toString().trim();
  return text.length > 0 ? text : null;
}

function normalizeNullableInt(value) {
  if (value === null || value === undefined || value === '') return null;
  const parsed = Number(value);
  if (!Number.isFinite(parsed)) return null;
  return Math.round(parsed);
}

function normalizeNullableDate(value) {
  const text = normalizeNullableString(value);
  if (!text) return null;
  return text;
}

function buildServiceTitle({ title, type }) {
  if (title) return title;

  switch (type) {
    case 'service':
      return 'Planerad service';
    case 'inspection':
      return 'Besiktning';
    case 'workshop':
      return 'Verkstadsbesök';
    case 'repair':
      return 'Planerad reparation';
    default:
      return 'Övrig åtgärd';
  }
}

function buildDueDescription({ triggerType, date, dueKilometer, dueOperatingHours }) {
  switch (triggerType) {
    case 'date':
      return date ? `Datum: ${date}` : 'Datum saknas';
    case 'kilometer':
      return dueKilometer != null ? `Vid ${dueKilometer} km` : 'Kilometer saknas';
    case 'operating_hours':
      return dueOperatingHours != null ? `Vid ${dueOperatingHours} drifttimmar` : 'Drifttimmar saknas';
    default:
      return 'Ingen förfallopunkt';
  }
}

async function getVehicleForCompany(vehicleId, companyId) {
  const result = await query(
    `SELECT id, registration_number, brand, model, type, kilometer, operating_hours
     FROM vehicles
     WHERE id = $1 AND company_id = $2`,
    [vehicleId, companyId]
  );

  return result.rows[0] ?? null;
}

async function getServiceWithVehicle(serviceId, companyId) {
  const result = await query(
    `SELECT
       s.*, 
       v.registration_number,
       v.brand,
       v.model,
       v.type AS vehicle_type,
       CONCAT_WS(' ', v.registration_number, v.brand, v.model) AS vehicle
     FROM services s
     JOIN vehicles v ON v.id = s.vehicle_id
     WHERE s.id = $1 AND s.company_id = $2`,
    [serviceId, companyId]
  );

  return result.rows[0] ?? null;
}

function validateServicePayload({ title, type, triggerType, date, dueKilometer, dueOperatingHours, status }) {
  if (!VALID_SERVICE_TYPES.has(type)) {
    return 'Ogiltig servicetyp';
  }

  if (!VALID_TRIGGER_TYPES.has(triggerType)) {
    return 'Ogiltig uppföljningstyp';
  }

  if (!VALID_SERVICE_STATUSES.has(status)) {
    return 'Ogiltig servicestatus';
  }

  if (triggerType === 'date' && !date) {
    return 'Datum krävs för datumstyrd service';
  }

  if (triggerType === 'kilometer' && (dueKilometer == null || dueKilometer < 0)) {
    return 'Kilometertal krävs för kilometerstyrd service';
  }

  if (triggerType === 'operating_hours' && (dueOperatingHours == null || dueOperatingHours < 0)) {
    return 'Drifttimmar krävs för timstyrd service';
  }

  return null;
}

export async function listServices(req, res) {
  const {
    vehicle_id: vehicleId,
    type,
    status,
    trigger_type: triggerType,
    upcoming,
  } = req.query;

  const params = [req.user.company_id];
  let sql = `
    SELECT
      s.*,
      v.registration_number,
      v.brand,
      v.model,
      v.type AS vehicle_type,
      CONCAT_WS(' ', v.registration_number, v.brand, v.model) AS vehicle
    FROM services s
    JOIN vehicles v ON v.id = s.vehicle_id
    WHERE s.company_id = $1
  `;

  if (vehicleId) {
    params.push(vehicleId);
    sql += ` AND s.vehicle_id = $${params.length}`;
  }

  if (type) {
    params.push(type);
    sql += ` AND s.type = $${params.length}`;
  }

  if (status) {
    params.push(status);
    sql += ` AND s.status = $${params.length}`;
  }

  if (triggerType) {
    params.push(triggerType);
    sql += ` AND s.trigger_type = $${params.length}`;
  }

  if (upcoming === 'true') {
    sql += ` AND s.status = 'planned'`;
  }

  sql += `
    ORDER BY
      CASE s.status
        WHEN 'planned' THEN 0
        WHEN 'done' THEN 1
        ELSE 2
      END,
      CASE WHEN s.trigger_type = 'date' THEN s.date END ASC NULLS LAST,
      CASE WHEN s.trigger_type = 'kilometer' THEN s.due_kilometer END ASC NULLS LAST,
      CASE WHEN s.trigger_type = 'operating_hours' THEN s.due_operating_hours END ASC NULLS LAST,
      s.created_at DESC
  `;

  const result = await query(sql, params);
  res.json(result.rows);
}

export async function createService(req, res) {
  const vehicleId = Number(req.body.vehicle_id);
  const type = normalizeNullableString(req.body.type) ?? 'service';
  const triggerType = normalizeNullableString(req.body.trigger_type) ?? 'date';
  const title = normalizeNullableString(req.body.title);
  const date = normalizeNullableDate(req.body.date);
  const dueKilometer = normalizeNullableInt(req.body.due_kilometer);
  const dueOperatingHours = normalizeNullableInt(req.body.due_operating_hours);
  const comment = normalizeNullableString(req.body.comment);
  const status = normalizeNullableString(req.body.status) ?? 'planned';

  if (!Number.isInteger(vehicleId) || vehicleId <= 0) {
    return res.status(400).json({ message: 'Ogiltigt fordon' });
  }

  const validationError = validateServicePayload({
    title,
    type,
    triggerType,
    date,
    dueKilometer,
    dueOperatingHours,
    status,
  });

  if (validationError) {
    return res.status(400).json({ message: validationError });
  }

  const vehicle = await getVehicleForCompany(vehicleId, req.user.company_id);
  if (!vehicle) {
    return res.status(404).json({ message: 'Fordon hittades inte' });
  }

  const result = await query(
    `INSERT INTO services (
      company_id,
      vehicle_id,
      title,
      type,
      trigger_type,
      date,
      due_kilometer,
      due_operating_hours,
      status,
      comment,
      created_by_user_id,
      created_by_name
    ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
    RETURNING id`,
    [
      req.user.company_id,
      vehicleId,
      buildServiceTitle({ title, type }),
      type,
      triggerType,
      date,
      dueKilometer,
      dueOperatingHours,
      status,
      comment,
      req.user.id,
      req.user.name,
    ]
  );

  const created = await getServiceWithVehicle(result.rows[0].id, req.user.company_id);

  await addHistoryEntry({
    companyId: req.user.company_id,
    vehicleId,
    serviceId: created.id,
    eventType: 'service_created',
    title: 'Service planerad',
    description: `${created.title} • ${buildDueDescription({
      triggerType: created.trigger_type,
      date: created.date,
      dueKilometer: created.due_kilometer,
      dueOperatingHours: created.due_operating_hours,
    })}${comment ? ` • ${comment}` : ''}`,
    performedByUserId: req.user.id,
    performedByName: req.user.name,
    performedByRole: req.user.role,
  });

  res.status(201).json(created);
}

export async function updateService(req, res) {
  const serviceId = Number(req.params.id);
  if (!Number.isInteger(serviceId) || serviceId <= 0) {
    return res.status(400).json({ message: 'Ogiltigt service-id' });
  }

  const current = await getServiceWithVehicle(serviceId, req.user.company_id);
  if (!current) {
    return res.status(404).json({ message: 'Service hittades inte' });
  }

  const nextStatus = normalizeNullableString(req.body.status) ?? current.status;
  const nextTitle = normalizeNullableString(req.body.title) ?? current.title;
  const nextType = normalizeNullableString(req.body.type) ?? current.type;
  const nextTriggerType = normalizeNullableString(req.body.trigger_type) ?? current.trigger_type;
  let nextDate = Object.prototype.hasOwnProperty.call(req.body, 'date')
    ? normalizeNullableDate(req.body.date)
    : current.date;
  const nextDueKilometer = Object.prototype.hasOwnProperty.call(req.body, 'due_kilometer')
    ? normalizeNullableInt(req.body.due_kilometer)
    : current.due_kilometer;
  const nextDueOperatingHours = Object.prototype.hasOwnProperty.call(req.body, 'due_operating_hours')
    ? normalizeNullableInt(req.body.due_operating_hours)
    : current.due_operating_hours;
  const nextComment = Object.prototype.hasOwnProperty.call(req.body, 'comment')
    ? normalizeNullableString(req.body.comment)
    : current.comment;
  const completedComment = normalizeNullableString(req.body.completed_comment);

  if ((nextStatus === 'done' || nextStatus === current.status) && nextTriggerType === 'date' && !nextDate) {
    nextDate = current.date;
  }

  const validationError = validateServicePayload({
    title: nextTitle,
    type: nextType,
    triggerType: nextTriggerType,
    date: nextDate,
    dueKilometer: nextDueKilometer,
    dueOperatingHours: nextDueOperatingHours,
    status: nextStatus,
  });

  if (validationError) {
    return res.status(400).json({ message: validationError });
  }

  const shouldSetCompleted = current.status !== 'done' && nextStatus === 'done';
  const shouldClearCompleted = current.status === 'done' && nextStatus !== 'done';
  const nextCompletedComment = nextStatus === 'done'
    ? (completedComment ?? current.completed_comment ?? nextComment)
    : (nextStatus === 'cancelled' ? completedComment ?? current.completed_comment : current.completed_comment);

  await query(
    `UPDATE services
     SET title = $1,
         type = $2,
         trigger_type = $3,
         date = $4,
         due_kilometer = $5,
         due_operating_hours = $6,
         status = $7,
         comment = $8,
         completed_comment = $9,
         updated_at = NOW(),
         completed_at = CASE
           WHEN $10::boolean THEN NOW()
           WHEN $11::boolean THEN NULL
           ELSE completed_at
         END,
         completed_by_user_id = CASE
           WHEN $10::boolean THEN $12
           WHEN $11::boolean THEN NULL
           ELSE completed_by_user_id
         END,
         completed_by_name = CASE
           WHEN $10::boolean THEN $13
           WHEN $11::boolean THEN NULL
           ELSE completed_by_name
         END
     WHERE id = $14 AND company_id = $15`,
    [
      nextTitle,
      nextType,
      nextTriggerType,
      nextDate,
      nextDueKilometer,
      nextDueOperatingHours,
      nextStatus,
      nextComment,
      nextCompletedComment,
      shouldSetCompleted,
      shouldClearCompleted,
      req.user.id,
      req.user.name,
      serviceId,
      req.user.company_id,
    ]
  );

  const updated = await getServiceWithVehicle(serviceId, req.user.company_id);

  if (current.status !== nextStatus) {
    let title = 'Service uppdaterad';
    let description = updated.title;

    if (nextStatus === 'done') {
      title = 'Service utförd';
      description = `${updated.title}${updated.completed_comment ? ` • ${updated.completed_comment}` : ''}`;
    } else if (nextStatus === 'cancelled') {
      title = 'Service avbokad';
      description = `${updated.title}${completedComment ? ` • ${completedComment}` : ''}`;
    } else {
      description = `${updated.title} • ${buildDueDescription({
        triggerType: updated.trigger_type,
        date: updated.date,
        dueKilometer: updated.due_kilometer,
        dueOperatingHours: updated.due_operating_hours,
      })}`;
    }

    await addHistoryEntry({
      companyId: req.user.company_id,
      vehicleId: updated.vehicle_id,
      serviceId: updated.id,
      eventType: `service_${nextStatus}`,
      title,
      description,
      performedByUserId: req.user.id,
      performedByName: req.user.name,
      performedByRole: req.user.role,
    });
  } else {
    await addHistoryEntry({
      companyId: req.user.company_id,
      vehicleId: updated.vehicle_id,
      serviceId: updated.id,
      eventType: 'service_updated',
      title: 'Service uppdaterad',
      description: `${updated.title} • ${buildDueDescription({
        triggerType: updated.trigger_type,
        date: updated.date,
        dueKilometer: updated.due_kilometer,
        dueOperatingHours: updated.due_operating_hours,
      })}${updated.comment ? ` • ${updated.comment}` : ''}`,
      performedByUserId: req.user.id,
      performedByName: req.user.name,
      performedByRole: req.user.role,
    });
  }

  res.json(updated);
}


export async function deleteService(req, res) {
  const serviceId = Number(req.params.id);
  if (!Number.isInteger(serviceId) || serviceId <= 0) {
    return res.status(400).json({ message: 'Ogiltigt service-id' });
  }

  const current = await getServiceWithVehicle(serviceId, req.user.company_id);
  if (!current) {
    return res.status(404).json({ message: 'Service hittades inte' });
  }

  await addHistoryEntry({
    companyId: req.user.company_id,
    vehicleId: current.vehicle_id,
    eventType: 'service_deleted',
    title: 'Service borttagen',
    description: `${current.title} • ${buildDueDescription({
      triggerType: current.trigger_type,
      date: current.date,
      dueKilometer: current.due_kilometer,
      dueOperatingHours: current.due_operating_hours,
    })}`,
    performedByUserId: req.user.id,
    performedByName: req.user.name,
    performedByRole: req.user.role,
  });

  await query(
    `DELETE FROM services WHERE id = $1 AND company_id = $2`,
    [serviceId, req.user.company_id]
  );

  res.json({ message: 'Service borttagen' });
}
