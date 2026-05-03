import { query } from '../config/db.js';
import { addHistoryEntry } from '../services/history.service.js';

function toSafeLimit(value, fallback = 100) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed <= 0) return fallback;
  return Math.min(Math.round(parsed), 300);
}

function normalizeQuery(value) {
  return (value ?? '').toString().trim();
}

function buildHistoryBaseSql() {
  return `
    SELECT
      h.*,
      v.registration_number,
      v.brand,
      v.model,
      CONCAT_WS(' ', v.registration_number, v.brand, v.model) AS vehicle,
      COALESCE(r.category, '') AS report_category,
      COALESCE(r.status, '') AS report_status,
      COALESCE(s.title, '') AS service_title,
      COALESCE(s.type, '') AS service_type,
      COALESCE(s.status, '') AS service_status
    FROM history h
    JOIN vehicles v ON v.id = h.vehicle_id AND v.company_id = h.company_id
    LEFT JOIN reports r ON r.id = h.report_id
    LEFT JOIN services s ON s.id = h.service_id
  `;
}

export async function vehicleHistory(req, res) {
  const vehicleId = Number(req.params.id);
  const limit = toSafeLimit(req.query.limit, 100);
  const search = normalizeQuery(req.query.search);

  const params = [req.user.company_id, vehicleId];
  let sql = `
    ${buildHistoryBaseSql()}
    WHERE h.company_id = $1 AND h.vehicle_id = $2
  `;

  if (search) {
    params.push(`%${search.toLowerCase()}%`);
    sql += `
      AND (
        LOWER(h.title) LIKE $${params.length}
        OR LOWER(COALESCE(h.description, '')) LIKE $${params.length}
        OR LOWER(COALESCE(r.category, '')) LIKE $${params.length}
        OR LOWER(COALESCE(s.title, '')) LIKE $${params.length}
        OR LOWER(v.registration_number) LIKE $${params.length}
      )
    `;
  }

  params.push(limit);
  sql += ` ORDER BY h.created_at DESC LIMIT $${params.length}`;

  const result = await query(sql, params);
  res.json(result.rows);
}

export async function companyHistory(req, res) {
  const limit = toSafeLimit(req.query.limit, 120);
  const search = normalizeQuery(req.query.search).toLowerCase();
  const vehicleId = Number(req.query.vehicle_id);
  const registrationNumber = normalizeQuery(req.query.registration_number).toLowerCase();

  const params = [req.user.company_id];
  let sql = `
    ${buildHistoryBaseSql()}
    WHERE h.company_id = $1
  `;

  if (Number.isInteger(vehicleId) && vehicleId > 0) {
    params.push(vehicleId);
    sql += ` AND h.vehicle_id = $${params.length}`;
  }

  if (registrationNumber) {
    params.push(`%${registrationNumber}%`);
    sql += ` AND LOWER(v.registration_number) LIKE $${params.length}`;
  }

  if (search) {
    params.push(`%${search}%`);
    sql += `
      AND (
        LOWER(h.title) LIKE $${params.length}
        OR LOWER(COALESCE(h.description, '')) LIKE $${params.length}
        OR LOWER(COALESCE(r.category, '')) LIKE $${params.length}
        OR LOWER(COALESCE(s.title, '')) LIKE $${params.length}
        OR LOWER(v.registration_number) LIKE $${params.length}
        OR LOWER(COALESCE(v.brand, '')) LIKE $${params.length}
        OR LOWER(COALESCE(v.model, '')) LIKE $${params.length}
      )
    `;
  }

  params.push(limit);
  sql += ` ORDER BY h.created_at DESC LIMIT $${params.length}`;

  const result = await query(sql, params);
  res.json(result.rows);
}

export async function deleteHistoryEntry(req, res) {
  const historyId = Number(req.params.id);
  if (!Number.isInteger(historyId) || historyId <= 0) {
    return res.status(400).json({ message: 'Ogiltigt historik-id' });
  }

  const current = await query(
    `${buildHistoryBaseSql()} WHERE h.company_id = $1 AND h.id = $2 LIMIT 1`,
    [req.user.company_id, historyId]
  );

  if (current.rows.length === 0) {
    return res.status(404).json({ message: 'Historikpost hittades inte' });
  }

  const item = current.rows[0];

  await query('DELETE FROM history WHERE id = $1 AND company_id = $2', [historyId, req.user.company_id]);

  await addHistoryEntry({
    companyId: req.user.company_id,
    vehicleId: item.vehicle_id,
    eventType: 'history_deleted',
    title: 'Historikpost borttagen',
    description: item.title,
    performedByUserId: req.user.id,
    performedByName: req.user.name,
    performedByRole: req.user.role,
  });

  res.json({ message: 'Historikposten togs bort', id: historyId });
}
