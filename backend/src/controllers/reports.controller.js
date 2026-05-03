import { query } from '../config/db.js';
import { addHistoryEntry } from '../services/history.service.js';
import { createNotification } from '../services/notification.service.js';
import { hasRoleAccess } from '../utils/permissions.js';

const VALID_REPORT_STATUSES = new Set(['new', 'in_progress', 'waiting_parts', 'done']);

const STATUS_LABELS = {
  new: 'Ny',
  in_progress: 'Påbörjad',
  waiting_parts: 'Väntar delar',
  done: 'Klar',
};

const HISTORY_TITLE_MAP = {
  new: 'Felrapport återöppnad',
  in_progress: 'Reparation påbörjad',
  waiting_parts: 'Väntar delar',
  done: 'Reparation klar',
};

function hasOwn(body, key) {
  return Object.prototype.hasOwnProperty.call(body ?? {}, key);
}

function normalizeNullableString(value) {
  if (value === null || value === undefined) return null;
  const text = value.toString().trim();
  return text.length > 0 ? text : null;
}

async function computeVehicleStatusFromOpenReports(companyId, vehicleId) {
  const result = await query(
    `SELECT status
     FROM reports
     WHERE company_id = $1
       AND vehicle_id = $2
       AND status IN ('new', 'in_progress', 'waiting_parts')`,
    [companyId, vehicleId]
  );

  const statuses = result.rows.map((row) => row.status);
  if (statuses.includes('in_progress') || statuses.includes('waiting_parts')) {
    return 'workshop';
  }
  if (statuses.includes('new')) {
    return 'fault';
  }
  return 'ok';
}

function buildReportListSql({ baseWhere, params, status, vehicleId }) {
  let sql = `
    SELECT
      r.*,
      v.registration_number,
      v.brand,
      v.model,
      v.type AS vehicle_type,
      CONCAT_WS(' ', v.registration_number, v.brand, v.model) AS vehicle,
      COALESCE(img.image_url, '') AS image_url,
      image_count.count AS image_count
    FROM reports r
    JOIN vehicles v ON v.id = r.vehicle_id
    LEFT JOIN LATERAL (
      SELECT image_url
      FROM images
      WHERE report_id = r.id
      ORDER BY created_at ASC, id ASC
      LIMIT 1
    ) img ON TRUE
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::int AS count
      FROM images
      WHERE report_id = r.id
    ) image_count ON TRUE
    WHERE ${baseWhere}
  `;

  if (status) {
    params.push(status);
    sql += ` AND r.status = $${params.length}`;
  }

  if (vehicleId) {
    params.push(vehicleId);
    sql += ` AND r.vehicle_id = $${params.length}`;
  }

  sql += ' ORDER BY r.created_at DESC';
  return sql;
}

async function getReportWithRelations(reportId, companyId) {
  const reportResult = await query(
    `SELECT
       r.*,
       v.registration_number,
       v.brand,
       v.model,
       v.type AS vehicle_type,
       CONCAT_WS(' ', v.registration_number, v.brand, v.model) AS vehicle,
       COALESCE(first_img.image_url, '') AS image_url,
       image_count.count AS image_count,
       COALESCE(
         JSON_AGG(
           JSON_BUILD_OBJECT(
             'id', i.id,
             'image_url', i.image_url,
             'created_at', i.created_at
           )
           ORDER BY i.created_at ASC, i.id ASC
         ) FILTER (WHERE i.id IS NOT NULL),
         '[]'::json
       ) AS images
     FROM reports r
     JOIN vehicles v ON v.id = r.vehicle_id
     LEFT JOIN images i ON i.report_id = r.id
     LEFT JOIN LATERAL (
       SELECT image_url
       FROM images
       WHERE report_id = r.id
       ORDER BY created_at ASC, id ASC
       LIMIT 1
     ) first_img ON TRUE
     LEFT JOIN LATERAL (
       SELECT COUNT(*)::int AS count
       FROM images
       WHERE report_id = r.id
     ) image_count ON TRUE
     WHERE r.id = $1 AND r.company_id = $2
     GROUP BY r.id, v.registration_number, v.brand, v.model, v.type, first_img.image_url, image_count.count`,
    [reportId, companyId]
  );

  return reportResult.rows[0] ?? null;
}

async function getAssignableUser(userId, companyId) {
  const result = await query(
    `SELECT id, name, email, role
     FROM users
     WHERE id = $1 AND company_id = $2`,
    [userId, companyId]
  );

  if (result.rows.length === 0) {
    return null;
  }

  const user = result.rows[0];
  return hasRoleAccess(user.role, ['verkstad']) ? user : null;
}

async function syncVehicleStatusAfterReportChange({ companyId, vehicleId, nextStatus }) {
  if (nextStatus === 'in_progress' || nextStatus === 'waiting_parts') {
    await query(
      `UPDATE vehicles
       SET status = 'workshop', updated_at = NOW()
       WHERE id = $1 AND company_id = $2`,
      [vehicleId, companyId]
    );
    return;
  }

  if (nextStatus === 'done') {
    const openReports = await query(
      `SELECT COUNT(*)::int AS count
       FROM reports
       WHERE vehicle_id = $1
         AND company_id = $2
         AND status IN ('new', 'in_progress', 'waiting_parts')`,
      [vehicleId, companyId]
    );

    if (openReports.rows[0].count === 0) {
      await query(
        `UPDATE vehicles
         SET status = 'ok', updated_at = NOW()
         WHERE id = $1 AND company_id = $2`,
        [vehicleId, companyId]
      );
    }
  }
}

export async function listReports(req, res) {
  const { status, vehicle_id: vehicleId } = req.query;
  const params = [req.user.company_id];
  const sql = buildReportListSql({
    baseWhere: 'r.company_id = $1',
    params,
    status,
    vehicleId,
  });

  const result = await query(sql, params);
  res.json(result.rows);
}

export async function getReport(req, res) {
  const reportId = Number(req.params.id);
  const report = await getReportWithRelations(reportId, req.user.company_id);

  if (!report) {
    return res.status(404).json({ message: 'Rapport hittades inte' });
  }

  const canViewAllReports = hasRoleAccess(req.user.role, ['verkstad']);
  const isOwner = report.reported_by_user_id === req.user.id;

  if (!canViewAllReports && !isOwner) {
    return res.status(403).json({ message: 'Du saknar behörighet att se denna rapport' });
  }

  res.json(report);
}

export async function createReport(req, res) {
  const { vehicle_id, category, description } = req.body;
  const result = await query(
    `INSERT INTO reports (
      company_id, vehicle_id, reported_by_user_id, reported_by_name, reported_by_role,
      category, description, status
    ) VALUES ($1,$2,$3,$4,$5,$6,$7,'new')
    RETURNING *`,
    [
      req.user.company_id,
      vehicle_id,
      req.user.id,
      req.user.name,
      req.user.role,
      category,
      description,
    ]
  );

  await query(
    `UPDATE vehicles SET status = 'fault', updated_at = NOW()
     WHERE id = $1 AND company_id = $2`,
    [vehicle_id, req.user.company_id]
  );

  await addHistoryEntry({
    companyId: req.user.company_id,
    vehicleId: vehicle_id,
    reportId: result.rows[0].id,
    eventType: 'report_created',
    title: 'Felrapport skapad',
    description,
    performedByUserId: req.user.id,
    performedByName: req.user.name,
    performedByRole: req.user.role,
  });

  const workshopUsers = await query(
    `SELECT id
     FROM users
     WHERE company_id = $1
       AND role IN ('verkstad', 'arbetsledare')
       AND id <> $2`,
    [req.user.company_id, req.user.id]
  );

  await Promise.all(
    workshopUsers.rows.map((user) => createNotification({
      companyId: req.user.company_id,
      userId: user.id,
      title: 'Ny felrapport',
      message: `${category} • ${description}`,
      type: 'new',
      relatedReportId: result.rows[0].id,
      relatedVehicleId: vehicle_id,
    }))
  );

  res.status(201).json(result.rows[0]);
}

export async function myReports(req, res) {
  const { status, vehicle_id: vehicleId } = req.query;
  const params = [req.user.company_id, req.user.id];
  const sql = buildReportListSql({
    baseWhere: 'r.company_id = $1 AND r.reported_by_user_id = $2',
    params,
    status,
    vehicleId,
  });

  const result = await query(sql, params);
  res.json(result.rows);
}

export async function updateReport(req, res) {
  const reportId = Number(req.params.id);

  if (!Number.isInteger(reportId) || reportId <= 0) {
    return res.status(400).json({ message: 'Ogiltigt rapport-id' });
  }

  const current = await getReportWithRelations(reportId, req.user.company_id);
  if (!current) {
    return res.status(404).json({ message: 'Rapport hittades inte' });
  }

  const canEditAnyReport = hasRoleAccess(req.user.role, ['verkstad']);
  const isOwner = current.reported_by_user_id === req.user.id;

  if (!canEditAnyReport && !isOwner) {
    return res.status(403).json({ message: 'Du saknar behörighet att ändra denna rapport' });
  }

  const nextCategory = normalizeNullableString(req.body.category) ?? current.category;
  const nextDescription = normalizeNullableString(req.body.description) ?? current.description;

  if (!nextCategory || !nextDescription) {
    return res.status(400).json({ message: 'Kategori och beskrivning krävs' });
  }

  const allowedCategories = ['motor','bromsar','däck','belysning','hydraulik','kaross','elektriskt','övrigt'];
  if (!allowedCategories.includes(nextCategory)) {
    return res.status(400).json({ message: 'Ogiltig kategori' });
  }

  const result = await query(
    `UPDATE reports
     SET category = $1,
         description = $2,
         updated_at = NOW()
     WHERE id = $3 AND company_id = $4
     RETURNING *`,
    [nextCategory, nextDescription, reportId, req.user.company_id]
  );

  if (nextCategory !== current.category || nextDescription !== current.description) {
    await addHistoryEntry({
      companyId: req.user.company_id,
      vehicleId: current.vehicle_id,
      reportId: current.id,
      eventType: 'report_updated',
      title: 'Felrapport uppdaterad',
      description: `${nextCategory} • ${nextDescription}`,
      performedByUserId: req.user.id,
      performedByName: req.user.name,
      performedByRole: req.user.role,
    });
  }

  const updatedReport = await getReportWithRelations(reportId, req.user.company_id);
  return res.json(updatedReport);
}

export async function updateReportStatus(req, res) {
  const reportId = Number(req.params.id);

  if (!Number.isInteger(reportId) || reportId <= 0) {
    return res.status(400).json({ message: 'Ogiltigt rapport-id' });
  }

  const current = await query(
    'SELECT * FROM reports WHERE id = $1 AND company_id = $2',
    [reportId, req.user.company_id]
  );

  if (current.rows.length === 0) {
    return res.status(404).json({ message: 'Rapport hittades inte' });
  }

  const report = current.rows[0];

  const requestedStatus = normalizeNullableString(req.body.status);
  const nextStatus = requestedStatus ?? report.status;

  if (!VALID_REPORT_STATUSES.has(nextStatus)) {
    return res.status(400).json({ message: 'Ogiltig status' });
  }

  const clearAssignment = Boolean(req.body.clear_assignment);
  const hasAssignedUserIdField = hasOwn(req.body, 'assigned_to_user_id');
  const hasFixDescriptionField = hasOwn(req.body, 'fix_description');

  let nextAssignedToUserId = report.assigned_to_user_id ?? null;
  let nextAssignedToName = normalizeNullableString(report.assigned_to_name);

  if (clearAssignment) {
    nextAssignedToUserId = null;
    nextAssignedToName = null;
  } else if (hasAssignedUserIdField) {
    const rawAssignedToUserId = req.body.assigned_to_user_id;

    if (rawAssignedToUserId === null || rawAssignedToUserId === '' || Number(rawAssignedToUserId) <= 0) {
      nextAssignedToUserId = null;
      nextAssignedToName = null;
    } else {
      const assignableUser = await getAssignableUser(Number(rawAssignedToUserId), req.user.company_id);

      if (!assignableUser) {
        return res.status(400).json({ message: 'Vald ansvarig användare är ogiltig' });
      }

      nextAssignedToUserId = assignableUser.id;
      nextAssignedToName = assignableUser.name;
    }
  } else if ((nextStatus === 'in_progress' || nextStatus === 'waiting_parts') && !nextAssignedToUserId) {
    nextAssignedToUserId = req.user.id;
    nextAssignedToName = req.user.name;
  }

  let nextFixDescription = normalizeNullableString(report.fix_description);
  if (hasFixDescriptionField) {
    nextFixDescription = normalizeNullableString(req.body.fix_description);
  }

  if (nextStatus === 'done' && !nextFixDescription) {
    return res.status(400).json({ message: 'Skriv vad som gjordes innan rapporten markeras som klar' });
  }

  const shouldSetFixedAt = nextStatus === 'done';
  const shouldClearFixedAt = report.status === 'done' && nextStatus !== 'done';

  await query(
    `UPDATE reports
     SET status = $1,
         assigned_to_user_id = $2,
         assigned_to_name = $3,
         fix_description = $4,
         updated_at = NOW(),
         fixed_at = CASE
           WHEN $5::boolean THEN NOW()
           WHEN $6::boolean THEN NULL
           ELSE fixed_at
         END
     WHERE id = $7 AND company_id = $8`,
    [
      nextStatus,
      nextAssignedToUserId,
      nextAssignedToName,
      nextFixDescription,
      shouldSetFixedAt,
      shouldClearFixedAt,
      reportId,
      req.user.company_id,
    ]
  );

  await syncVehicleStatusAfterReportChange({
    companyId: req.user.company_id,
    vehicleId: report.vehicle_id,
    nextStatus,
  });

  const statusChanged = nextStatus !== report.status;
  const assignmentChanged = (nextAssignedToUserId ?? null) !== (report.assigned_to_user_id ?? null)
    || (nextAssignedToName ?? null) !== (normalizeNullableString(report.assigned_to_name));
  const fixDescriptionChanged = (nextFixDescription ?? null) !== (normalizeNullableString(report.fix_description));

  if (assignmentChanged) {
    await addHistoryEntry({
      companyId: req.user.company_id,
      vehicleId: report.vehicle_id,
      reportId: report.id,
      eventType: 'assignment_changed',
      title: nextAssignedToName ? 'Ansvarig mekaniker tilldelad' : 'Ansvarig mekaniker borttagen',
      description: nextAssignedToName
        ? `Ansvarig mekaniker: ${nextAssignedToName}`
        : 'Ingen ansvarig mekaniker är tilldelad längre',
      performedByUserId: req.user.id,
      performedByName: req.user.name,
      performedByRole: req.user.role,
    });
  }

  if (statusChanged) {
    await addHistoryEntry({
      companyId: req.user.company_id,
      vehicleId: report.vehicle_id,
      reportId: report.id,
      eventType: nextStatus,
      title: HISTORY_TITLE_MAP[nextStatus] || 'Status ändrad',
      description: nextFixDescription ?? `Status ändrad till ${STATUS_LABELS[nextStatus] ?? nextStatus}`,
      performedByUserId: req.user.id,
      performedByName: req.user.name,
      performedByRole: req.user.role,
    });
  } else if (fixDescriptionChanged && nextFixDescription) {
    await addHistoryEntry({
      companyId: req.user.company_id,
      vehicleId: report.vehicle_id,
      reportId: report.id,
      eventType: 'fix_description_updated',
      title: 'Åtgärdsanteckning uppdaterad',
      description: nextFixDescription,
      performedByUserId: req.user.id,
      performedByName: req.user.name,
      performedByRole: req.user.role,
    });
  }

  const reporterMessages = [];
  if (statusChanged) {
    reporterMessages.push(`Status: ${STATUS_LABELS[nextStatus] ?? nextStatus}`);
  }
  if (assignmentChanged && nextAssignedToName) {
    reporterMessages.push(`Ansvarig: ${nextAssignedToName}`);
  }
  if (fixDescriptionChanged && nextFixDescription) {
    reporterMessages.push('Åtgärdstext uppdaterad');
  }

  if (reporterMessages.length > 0) {
    await createNotification({
      companyId: req.user.company_id,
      userId: report.reported_by_user_id,
      title: statusChanged ? (HISTORY_TITLE_MAP[nextStatus] || 'Ärende uppdaterat') : 'Ärende uppdaterat',
      message: reporterMessages.join(' • '),
      type: nextStatus,
      relatedReportId: report.id,
      relatedVehicleId: report.vehicle_id,
    });
  }

  if (
    assignmentChanged
    && nextAssignedToUserId
    && nextAssignedToUserId !== report.reported_by_user_id
  ) {
    await createNotification({
      companyId: req.user.company_id,
      userId: nextAssignedToUserId,
      title: 'Du har tilldelats ett ärende',
      message: `${report.category} på ${report.id ? `rapport #${report.id}` : 'ett ärende'}${nextStatus ? ` • Status: ${STATUS_LABELS[nextStatus] ?? nextStatus}` : ''}`,
      type: 'assignment_changed',
      relatedReportId: report.id,
      relatedVehicleId: report.vehicle_id,
    });
  }

  const updatedReport = await getReportWithRelations(reportId, req.user.company_id);
  res.json(updatedReport);
}

export async function deleteReport(req, res) {
  const reportId = Number(req.params.id);

  if (!Number.isInteger(reportId) || reportId <= 0) {
    return res.status(400).json({ message: 'Ogiltigt rapport-id' });
  }

  const report = await getReportWithRelations(reportId, req.user.company_id);
  if (!report) {
    return res.status(404).json({ message: 'Rapport hittades inte' });
  }

  await addHistoryEntry({
    companyId: req.user.company_id,
    vehicleId: report.vehicle_id,
    reportId: report.id,
    eventType: 'report_deleted',
    title: 'Felrapport borttagen',
    description: `${report.category} • ${report.description}`,
    performedByUserId: req.user.id,
    performedByName: req.user.name,
    performedByRole: req.user.role,
  });

  await query('DELETE FROM reports WHERE id = $1 AND company_id = $2', [reportId, req.user.company_id]);

  await syncVehicleStatusAfterReportChange({
    companyId: req.user.company_id,
    vehicleId: report.vehicle_id,
    nextStatus: 'done',
  });

  res.json({
    message: 'Rapporten togs bort',
    id: reportId,
  });
}
