import { query } from '../config/db.js';

export async function addHistoryEntry({
  companyId,
  vehicleId,
  reportId = null,
  serviceId = null,
  eventType,
  title,
  description,
  performedByUserId = null,
  performedByName = null,
  performedByRole = null,
}) {
  await query(
    `INSERT INTO history (
      company_id, vehicle_id, report_id, service_id, event_type, title, description,
      performed_by_user_id, performed_by_name, performed_by_role
    ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
    [
      companyId,
      vehicleId,
      reportId,
      serviceId,
      eventType,
      title,
      description,
      performedByUserId,
      performedByName,
      performedByRole,
    ]
  );
}