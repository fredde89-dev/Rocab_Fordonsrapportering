import { query } from '../config/db.js';
import { hasRoleAccess } from '../utils/permissions.js';
import { firstNonEmpty, parseOptionalInt, parseSpreadsheetRows } from '../utils/spreadsheetImport.js';

function normalizeNullableString(value) {
  if (value === null || value === undefined) return null;
  const text = value.toString().trim();
  return text.length > 0 ? text : null;
}

const safeSortColumns = {
  registration_number: 'v.registration_number',
  brand: 'v.brand',
  model: 'v.model',
  type: 'v.type',
  status: 'v.status',
  year: 'v.year',
  updated_at: 'v.updated_at',
  open_reports: 'COALESCE(open_reports.count, 0)',
  planned_services: 'COALESCE(planned_services.count, 0)',
};

const VEHICLE_INSERT_COLUMNS = [
  'company_id',
  'vehicle_id',
  'registration_number',
  'brand',
  'model',
  'year',
  'type',
  'kilometer',
  'operating_hours',
  'vin',
  'notes',
  'axle_1_serial',
  'axle_2_serial',
  'axle_3_serial',
  'axle_4_serial',
  'axle_5_serial',
  'status',
];

function buildInsertPlaceholders(count, start = 1) {
  return Array.from({ length: count }, (_, index) => `$${start + index}`).join(',');
}

function buildVehicleInsertSql() {
  return `INSERT INTO vehicles (${VEHICLE_INSERT_COLUMNS.join(', ')}) VALUES (${buildInsertPlaceholders(VEHICLE_INSERT_COLUMNS.length)})`;
}

function buildVehicleSelect() {
  return `
    SELECT
      v.*,
      (v.archived_at IS NOT NULL) AS is_archived,
      COALESCE(open_reports.count, 0) AS open_reports_count,
      COALESCE(planned_services.count, 0) AS planned_services_count,
      COALESCE(overdue_services.count, 0) AS overdue_services_count,
      COALESCE(total_services.count, 0) AS total_services_count,
      COALESCE(total_history.count, 0) AS total_history_count,
      COALESCE(total_reports.count, 0) AS total_reports_count
    FROM vehicles v
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::int AS count
      FROM reports r
      WHERE r.vehicle_id = v.id
        AND r.company_id = v.company_id
        AND r.status IN ('new', 'in_progress', 'waiting_parts')
    ) open_reports ON TRUE
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::int AS count
      FROM services s
      WHERE s.vehicle_id = v.id
        AND s.company_id = v.company_id
        AND s.status = 'planned'
    ) planned_services ON TRUE
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::int AS count
      FROM services s
      WHERE s.vehicle_id = v.id
        AND s.company_id = v.company_id
        AND s.status = 'planned'
        AND (
          (s.trigger_type = 'date' AND s.date IS NOT NULL AND s.date < CURRENT_DATE)
          OR (s.trigger_type = 'kilometer' AND s.due_kilometer IS NOT NULL AND s.due_kilometer <= COALESCE(v.kilometer, 0))
          OR (s.trigger_type = 'operating_hours' AND s.due_operating_hours IS NOT NULL AND s.due_operating_hours <= COALESCE(v.operating_hours, 0))
        )
    ) overdue_services ON TRUE
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::int AS count
      FROM services s
      WHERE s.vehicle_id = v.id
        AND s.company_id = v.company_id
    ) total_services ON TRUE
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::int AS count
      FROM history h
      WHERE h.vehicle_id = v.id
        AND h.company_id = v.company_id
    ) total_history ON TRUE
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::int AS count
      FROM reports r
      WHERE r.vehicle_id = v.id
        AND r.company_id = v.company_id
    ) total_reports ON TRUE
  `;
}

async function getVehicleBase(vehicleId, companyId) {
  const result = await query(
    `${buildVehicleSelect()}
     WHERE v.id = $1 AND v.company_id = $2`,
    [vehicleId, companyId]
  );

  return result.rows[0] ?? null;
}

async function getVehicleActiveReports(vehicleId, companyId) {
  const result = await query(
    `SELECT
       r.*, 
       v.registration_number,
       v.brand,
       v.model,
       CONCAT_WS(' ', v.registration_number, v.brand, v.model) AS vehicle,
       COALESCE(first_img.image_url, '') AS image_url,
       image_count.count AS image_count
     FROM reports r
     JOIN vehicles v ON v.id = r.vehicle_id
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
     WHERE r.vehicle_id = $1
       AND r.company_id = $2
       AND r.status IN ('new', 'in_progress', 'waiting_parts')
     ORDER BY r.created_at DESC`,
    [vehicleId, companyId]
  );

  return result.rows;
}

async function getVehicleServices(vehicleId, companyId) {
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
     WHERE s.vehicle_id = $1 AND s.company_id = $2
     ORDER BY
       CASE s.status
         WHEN 'planned' THEN 0
         WHEN 'done' THEN 1
         ELSE 2
       END,
       CASE WHEN s.trigger_type = 'date' THEN s.date END ASC NULLS LAST,
       CASE WHEN s.trigger_type = 'kilometer' THEN s.due_kilometer END ASC NULLS LAST,
       CASE WHEN s.trigger_type = 'operating_hours' THEN s.due_operating_hours END ASC NULLS LAST,
       s.created_at DESC`,
    [vehicleId, companyId]
  );

  return result.rows;
}

async function getVehicleHistoryItems(vehicleId, companyId, limit = 25) {
  const result = await query(
    `SELECT
       h.*,
       COALESCE(r.category, '') AS report_category,
       COALESCE(r.status, '') AS report_status,
       COALESCE(s.title, '') AS service_title,
       COALESCE(s.type, '') AS service_type,
       COALESCE(s.status, '') AS service_status
     FROM history h
     LEFT JOIN reports r ON r.id = h.report_id
     LEFT JOIN services s ON s.id = h.service_id
     WHERE h.company_id = $1 AND h.vehicle_id = $2
     ORDER BY h.created_at DESC
     LIMIT $3`,
    [companyId, vehicleId, limit]
  );

  return result.rows;
}

function parseBoolean(value) {
  if (value === true || value === 'true' || value === '1' || value === 1) return true;
  return false;
}

export async function listVehicles(req, res) {
  const { search, type, status, include_archived: includeArchivedRaw, sort_by: sortByRaw, sort_order: sortOrderRaw } = req.query;
  const includeArchived = parseBoolean(includeArchivedRaw);
  const sortBy = safeSortColumns[sortByRaw] ? sortByRaw : 'registration_number';
  const sortOrder = (sortOrderRaw ?? '').toString().toLowerCase() === 'desc' ? 'DESC' : 'ASC';

  const params = [req.user.company_id];
  let sql = `
    ${buildVehicleSelect()}
    WHERE v.company_id = $1
  `;

  if (!includeArchived) {
    sql += ' AND v.archived_at IS NULL';
  }

  if (search) {
    params.push(`%${search.toUpperCase()}%`);
    sql += `
      AND (
        UPPER(v.registration_number) LIKE $${params.length}
        OR UPPER(v.brand) LIKE $${params.length}
        OR UPPER(v.model) LIKE $${params.length}
        OR UPPER(v.vehicle_id) LIKE $${params.length}
        OR UPPER(COALESCE(v.vin, '')) LIKE $${params.length}
      )
    `;
  }

  if (type) {
    params.push(type);
    sql += ` AND v.type = $${params.length}`;
  }

  if (status) {
    params.push(status);
    sql += ` AND v.status = $${params.length}`;
  }

  sql += ` ORDER BY (v.archived_at IS NOT NULL) ASC, ${safeSortColumns[sortBy]} ${sortOrder}, v.registration_number ASC`;
  const result = await query(sql, params);
  res.json(result.rows);
}

export async function getVehicle(req, res) {
  const vehicleId = Number(req.params.id);
  const vehicle = await getVehicleBase(vehicleId, req.user.company_id);

  if (!vehicle) {
    return res.status(404).json({ message: 'Fordon hittades inte' });
  }

  const canViewHistory = hasRoleAccess(req.user.role, ['verkstad']);

  const [allActiveReports, services, history] = await Promise.all([
    getVehicleActiveReports(vehicleId, req.user.company_id),
    getVehicleServices(vehicleId, req.user.company_id),
    canViewHistory
      ? getVehicleHistoryItems(vehicleId, req.user.company_id, 25)
      : Promise.resolve([]),
  ]);

  const activeReports = canViewHistory
    ? allActiveReports
    : allActiveReports.filter((item) => Number(item.reported_by_user_id) === Number(req.user.id));

  const plannedServices = services.filter((item) => item.status === 'planned');
  const completedServices = services.filter((item) => item.status === 'done').slice(0, 10);

  res.json({
    ...vehicle,
    active_reports: activeReports,
    service_bookings: plannedServices,
    recent_services: completedServices,
    history,
    axle_serials: buildAxleSerialArray(vehicle),
  });
}

export async function createVehicle(req, res) {
  const {
    vehicle_id,
    registration_number,
    brand,
    model,
    year,
    type,
    kilometer,
    operating_hours,
    vin,
    notes,
    axle_1_serial,
    axle_2_serial,
    axle_3_serial,
    axle_4_serial,
    axle_5_serial,
    status = 'ok',
  } = req.body;

  const payload = [
    req.user.company_id,
    normalizeNullableString(vehicle_id) ?? normalizeNullableString(registration_number),
    normalizeNullableString(registration_number),
    normalizeNullableString(brand),
    normalizeNullableString(model),
    year || null,
    type,
    kilometer || 0,
    operating_hours || null,
    normalizeNullableString(vin),
    normalizeNullableString(notes),
    normalizeNullableString(axle_1_serial),
    normalizeNullableString(axle_2_serial),
    normalizeNullableString(axle_3_serial),
    normalizeNullableString(axle_4_serial),
    normalizeNullableString(axle_5_serial),
    status,
  ];

  const result = await query(
    `${buildVehicleInsertSql()} RETURNING *`,
    payload
  );

  res.status(201).json(result.rows[0]);
}

export async function updateVehicle(req, res) {
  const {
    vehicle_id,
    registration_number,
    brand,
    model,
    year,
    type,
    kilometer,
    operating_hours,
    vin,
    notes,
    axle_1_serial,
    axle_2_serial,
    axle_3_serial,
    axle_4_serial,
    axle_5_serial,
    status,
  } = req.body;

  const result = await query(
    `UPDATE vehicles
     SET vehicle_id = COALESCE($1, vehicle_id),
         registration_number = COALESCE($2, registration_number),
         brand = COALESCE($3, brand),
         model = COALESCE($4, model),
         year = COALESCE($5, year),
         type = COALESCE($6, type),
         kilometer = COALESCE($7, kilometer),
         operating_hours = COALESCE($8, operating_hours),
         vin = COALESCE($9, vin),
         notes = COALESCE($10, notes),
         axle_1_serial = COALESCE($11, axle_1_serial),
         axle_2_serial = COALESCE($12, axle_2_serial),
         axle_3_serial = COALESCE($13, axle_3_serial),
         axle_4_serial = COALESCE($14, axle_4_serial),
         axle_5_serial = COALESCE($15, axle_5_serial),
         status = COALESCE($16, status),
         updated_at = NOW()
     WHERE id = $17 AND company_id = $18
     RETURNING *`,
    [
      normalizeNullableString(vehicle_id),
      normalizeNullableString(registration_number),
      normalizeNullableString(brand),
      normalizeNullableString(model),
      year,
      type,
      kilometer,
      operating_hours,
      normalizeNullableString(vin),
      normalizeNullableString(notes),
      normalizeNullableString(axle_1_serial),
      normalizeNullableString(axle_2_serial),
      normalizeNullableString(axle_3_serial),
      normalizeNullableString(axle_4_serial),
      normalizeNullableString(axle_5_serial),
      status,
      req.params.id,
      req.user.company_id,
    ]
  );

  if (result.rows.length === 0) {
    return res.status(404).json({ message: 'Fordon hittades inte' });
  }

  res.json(result.rows[0]);
}

export async function archiveVehicle(req, res) {
  const vehicleId = Number(req.params.id);
  const result = await query(
    `UPDATE vehicles
     SET archived_at = NOW(),
         archived_by_user_id = $1,
         updated_at = NOW()
     WHERE id = $2 AND company_id = $3 AND archived_at IS NULL
     RETURNING id, registration_number, archived_at`,
    [req.user.id, vehicleId, req.user.company_id]
  );

  if (result.rows.length === 0) {
    const existing = await getVehicleBase(vehicleId, req.user.company_id);
    if (!existing) {
      return res.status(404).json({ message: 'Fordon hittades inte' });
    }
    return res.status(409).json({ message: 'Fordonet är redan arkiverat' });
  }

  res.json({
    message: 'Fordonet arkiverades',
    ...result.rows[0],
  });
}

export async function unarchiveVehicle(req, res) {
  const vehicleId = Number(req.params.id);
  const result = await query(
    `UPDATE vehicles
     SET archived_at = NULL,
         archived_by_user_id = NULL,
         updated_at = NOW()
     WHERE id = $1 AND company_id = $2 AND archived_at IS NOT NULL
     RETURNING id, registration_number`,
    [vehicleId, req.user.company_id]
  );

  if (result.rows.length === 0) {
    const existing = await getVehicleBase(vehicleId, req.user.company_id);
    if (!existing) {
      return res.status(404).json({ message: 'Fordon hittades inte' });
    }
    return res.status(409).json({ message: 'Fordonet är redan aktivt' });
  }

  res.json({
    message: 'Fordonet återställdes från arkiv',
    ...result.rows[0],
  });
}

export async function deleteVehicle(req, res) {
  const vehicleId = Number(req.params.id);

  const existing = await query(
    `SELECT
       v.id,
       v.registration_number,
       v.archived_at,
       COALESCE(report_count.count, 0) AS report_count,
       COALESCE(service_count.count, 0) AS service_count,
       COALESCE(history_count.count, 0) AS history_count
     FROM vehicles v
     LEFT JOIN LATERAL (
       SELECT COUNT(*)::int AS count
       FROM reports r
       WHERE r.vehicle_id = v.id AND r.company_id = v.company_id
     ) report_count ON TRUE
     LEFT JOIN LATERAL (
       SELECT COUNT(*)::int AS count
       FROM services s
       WHERE s.vehicle_id = v.id AND s.company_id = v.company_id
     ) service_count ON TRUE
     LEFT JOIN LATERAL (
       SELECT COUNT(*)::int AS count
       FROM history h
       WHERE h.vehicle_id = v.id AND h.company_id = v.company_id
     ) history_count ON TRUE
     WHERE v.id = $1 AND v.company_id = $2`,
    [vehicleId, req.user.company_id]
  );

  if (existing.rows.length === 0) {
    return res.status(404).json({ message: 'Fordon hittades inte' });
  }

  const vehicle = existing.rows[0];
  const hasRelatedData = Number(vehicle.report_count) > 0 || Number(vehicle.service_count) > 0 || Number(vehicle.history_count) > 0;

  if (hasRelatedData) {
    return res.status(409).json({
      message: 'Fordon med rapporter, service eller historik kan inte tas bort permanent. Arkivera fordonet istället.',
    });
  }

  await query(
    `DELETE FROM vehicles
     WHERE id = $1 AND company_id = $2`,
    [vehicleId, req.user.company_id]
  );

  return res.json({
    message: 'Fordonet togs bort permanent',
    id: vehicleId,
    registration_number: vehicle.registration_number,
  });
}


function normalizeVehicleType(value) {
  const type = (value ?? '').toString().trim().toLowerCase();
  switch (type) {
    case 'truck':
    case 'lastbil':
      return 'lastbil';
    case 'trailer':
    case 'slap':
    case 'släp':
      return 'släp';
    case 'maskin':
    case 'machine':
      return 'maskin';
    case 'flak':
    case 'lastvaxlarflak':
    case 'lastväxlarflak':
      return 'lastväxlarflak';
    case 'personbil':
    case 'car':
      return 'personbil';
    case 'redskap':
    case 'attachment':
      return 'redskap';
    default:
      return type;
  }
}

function normalizeVehicleStatus(value) {
  const status = (value ?? '').toString().trim().toLowerCase();
  switch (status) {
    case 'ok':
      return 'ok';
    case 'fault':
    case 'fel':
      return 'fault';
    case 'service':
      return 'service';
    case 'verkstad':
    case 'workshop':
      return 'workshop';
    case 'kor_ej':
    case 'korej':
    case 'kör ej':
    case 'do_not_use':
      return 'do_not_use';
    default:
      return status || 'ok';
  }
}

function usesKilometer(type) {
  return type === 'lastbil' || type === 'personbil';
}

function usesOperatingHours(type) {
  return type === 'maskin';
}

function buildAxleSerialArray(source) {
  return [1, 2, 3, 4, 5]
    .map((index) => normalizeNullableString(source[`axle_${index}_serial`]))
    .filter(Boolean);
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
  if (statuses.includes('in_progress') || statuses.includes('waiting_parts')) return 'workshop';
  if (statuses.includes('new')) return 'fault';
  return 'ok';
}

export async function importVehiclesSpreadsheet(req, res) {
  const dryRun = parseBoolean(req.query.dry_run);

  if (!req.file?.buffer) {
    return res.status(400).json({ message: 'Ingen Excel- eller CSV-fil skickades med' });
  }

  const rows = parseSpreadsheetRows(req.file.buffer, req.file.originalname);
  if (rows.length === 0) {
    return res.status(400).json({ message: 'Filen innehöll inga fordonsrader' });
  }

  const summary = { totalRows: rows.length, created: 0, updated: 0, errors: [] };

  for (const row of rows) {
    try {
      const registrationNumber = firstNonEmpty(row, ['registration_number', 'registreringsnummer', 'regnummer', 'reg_nr']);
      const vehicleId = firstNonEmpty(row, ['vehicle_id', 'fordons_id', 'internt_fordons_id', 'fordonsid']);
      const brand = firstNonEmpty(row, ['brand', 'märke', 'marke']);
      const model = firstNonEmpty(row, ['model', 'modell']);
      const type = normalizeVehicleType(firstNonEmpty(row, ['type', 'typ']));
      const status = normalizeVehicleStatus(firstNonEmpty(row, ['status', 'lage', 'läge']));
      const year = parseOptionalInt(firstNonEmpty(row, ['year', 'arsmodell', 'årsmodell']));
      const kilometer = parseOptionalInt(firstNonEmpty(row, ['kilometer', 'km'])) ?? 0;
      const operatingHours = parseOptionalInt(firstNonEmpty(row, ['operating_hours', 'drifttimmar', 'drifttimme', 'hours']));
      const vin = firstNonEmpty(row, ['vin', 'vin_chassi', 'chassi', 'vin_chassis']);
      const notes = firstNonEmpty(row, ['notes', 'anteckningar', 'anteckning']);
      const axle1 = firstNonEmpty(row, ['axle_1_serial', 'axel_1_serienummer', 'axel1', 'axel1_serienummer']);
      const axle2 = firstNonEmpty(row, ['axle_2_serial', 'axel_2_serienummer', 'axel2', 'axel2_serienummer']);
      const axle3 = firstNonEmpty(row, ['axle_3_serial', 'axel_3_serienummer', 'axel3', 'axel3_serienummer']);
      const axle4 = firstNonEmpty(row, ['axle_4_serial', 'axel_4_serienummer', 'axel4', 'axel4_serienummer']);
      const axle5 = firstNonEmpty(row, ['axle_5_serial', 'axel_5_serienummer', 'axel5', 'axel5_serienummer']);

      if (!registrationNumber || !brand || !model || !type) {
        throw new Error('Registreringsnummer, märke, modell och typ krävs');
      }

      if (!['lastbil', 'släp', 'maskin', 'lastväxlarflak', 'personbil', 'redskap'].includes(type)) {
        throw new Error(`Ogiltig fordonstyp: ${type}`);
      }

      const existing = await query(
        `SELECT v.id, v.status,
                COALESCE((SELECT COUNT(*)::int FROM reports r WHERE r.company_id = v.company_id AND r.vehicle_id = v.id AND r.status IN ('new','in_progress','waiting_parts')), 0) AS open_report_count
         FROM vehicles v
         WHERE v.company_id = $1 AND UPPER(v.registration_number) = $2
         LIMIT 1`,
        [req.user.company_id, registrationNumber.toUpperCase()]
      );

      let effectiveStatus = status || 'ok';
      if (existing.rows.length > 0 && Number(existing.rows[0].open_report_count) > 0) {
        effectiveStatus = await computeVehicleStatusFromOpenReports(req.user.company_id, existing.rows[0].id);
      }

      const payload = [
        vehicleId || registrationNumber,
        registrationNumber,
        brand,
        model,
        year,
        type,
        usesKilometer(type) ? kilometer : 0,
        usesOperatingHours(type) ? operatingHours : null,
        vin || null,
        notes || null,
        axle1 || null,
        axle2 || null,
        axle3 || null,
        axle4 || null,
        axle5 || null,
        effectiveStatus || 'ok',
      ];

      if (existing.rows.length > 0) {
        if (!dryRun) {
          await query(
            `UPDATE vehicles
             SET vehicle_id = $1,
                 registration_number = $2,
                 brand = $3,
                 model = $4,
                 year = $5,
                 type = $6,
                 kilometer = $7,
                 operating_hours = $8,
                 vin = $9,
                 notes = $10,
                 axle_1_serial = $11,
                 axle_2_serial = $12,
                 axle_3_serial = $13,
                 axle_4_serial = $14,
                 axle_5_serial = $15,
                 status = $16,
                 updated_at = NOW()
             WHERE id = $17 AND company_id = $18`,
            [...payload, existing.rows[0].id, req.user.company_id]
          );
        }
        summary.updated += 1;
      } else {
        if (!dryRun) {
          await query(
            buildVehicleInsertSql(),
            [req.user.company_id, ...payload]
          );
        }
        summary.created += 1;
      }
    } catch (error) {
      summary.errors.push({ row: row._rowNumber, message: error.message });
    }
  }

  return res.json({
    message: `${dryRun ? 'Förhandsgranskning klar' : 'Import klar'}: ${summary.created} skapade, ${summary.updated} uppdaterade, ${summary.errors.length} fel`,
    dry_run: dryRun,
    ...summary,
  });
}
