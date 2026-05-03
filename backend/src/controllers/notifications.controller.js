import { query } from '../config/db.js';

export async function listNotifications(req, res) {
  const result = await query(
    `SELECT * FROM notifications
     WHERE company_id = $1 AND user_id = $2
     ORDER BY created_at DESC`,
    [req.user.company_id, req.user.id]
  );
  res.json(result.rows);
}

export async function markNotificationRead(req, res) {
  const result = await query(
    `UPDATE notifications
     SET read_status = TRUE
     WHERE id = $1 AND user_id = $2
     RETURNING *`,
    [req.params.id, req.user.id]
  );

  if (result.rows.length === 0) {
    return res.status(404).json({ message: 'Notis hittades inte' });
  }
  res.json(result.rows[0]);
}