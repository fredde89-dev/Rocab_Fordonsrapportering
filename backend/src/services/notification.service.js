import { query } from '../config/db.js';

export async function createNotification({
  companyId,
  userId,
  title,
  message,
  type,
  relatedReportId = null,
  relatedVehicleId = null,
}) {
  await query(
    `INSERT INTO notifications (
      company_id, user_id, title, message, type, related_report_id, related_vehicle_id
    ) VALUES ($1,$2,$3,$4,$5,$6,$7)`,
    [companyId, userId, title, message, type, relatedReportId, relatedVehicleId]
  );
}