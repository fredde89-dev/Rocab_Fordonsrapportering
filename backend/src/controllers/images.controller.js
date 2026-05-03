import { query } from '../config/db.js';
import { hasRoleAccess } from '../utils/permissions.js';
import { saveUploadedImage } from '../services/fileStorage.service.js';

export async function uploadReportImage(req, res) {
  try {
    if (!req.file) {
      return res.status(400).json({ message: 'Ingen bild uppladdad' });
    }

    const reportId = Number(req.params.id);

    const reportResult = await query(
      'SELECT * FROM reports WHERE id = $1 AND company_id = $2',
      [reportId, req.user.company_id]
    );

    if (reportResult.rows.length === 0) {
      return res.status(404).json({ message: 'Rapport hittades inte' });
    }

    const report = reportResult.rows[0];
    const canManageAllReports = hasRoleAccess(req.user.role, ['verkstad']);
    const isOwner = report.reported_by_user_id === req.user.id;

    if (!canManageAllReports && !isOwner) {
      return res.status(403).json({ message: 'Du saknar behörighet att ladda upp bild till denna rapport' });
    }

    const storedImage = await saveUploadedImage(req.file);

    const result = await query(
      `INSERT INTO images (report_id, image_url)
       VALUES ($1, $2)
       RETURNING *`,
      [reportId, storedImage.imageUrl]
    );

    res.status(201).json(result.rows[0]);
  } catch (error) {
    res.status(500).json({ message: 'Kunde inte ladda upp bild', error: error.message });
  }
}
