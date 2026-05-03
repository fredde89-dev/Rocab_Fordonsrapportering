import bcrypt from 'bcryptjs';
import { query } from '../config/db.js';
import { hasRoleAccess } from '../utils/permissions.js';
import { firstNonEmpty, parseSpreadsheetRows } from '../utils/spreadsheetImport.js';

export async function listAssignableUsers(req, res) {
  const result = await query(
    `SELECT id, name, email, role, created_at
     FROM users
     WHERE company_id = $1
       AND role IN ('verkstad', 'arbetsledare')
     ORDER BY
       CASE
         WHEN role = 'arbetsledare' THEN 0
         WHEN role = 'verkstad' THEN 1
         ELSE 2
       END,
       LOWER(name) ASC`,
    [req.user.company_id]
  );

  res.json(result.rows);
}

export async function listUsers(req, res) {
  const result = await query(
    'SELECT id, name, email, role, created_at FROM users WHERE company_id = $1 ORDER BY LOWER(name) ASC',
    [req.user.company_id]
  );
  res.json(result.rows);
}

export async function createUser(req, res) {
  const { name, email, password, role } = req.body;

  if (!name || !email || !password || !role) {
    return res.status(400).json({ message: 'Namn, e-post, lösenord och roll krävs' });
  }

  if (!hasRoleAccess(role, ['chaufför'])) {
    return res.status(400).json({ message: 'Ogiltig roll' });
  }

  const hash = await bcrypt.hash(password, 10);
  const result = await query(
    `INSERT INTO users (company_id, name, email, password_hash, role)
     VALUES ($1,$2,$3,$4,$5)
     RETURNING id, name, email, role, created_at`,
    [req.user.company_id, name.trim(), email.trim().toLowerCase(), hash, role]
  );
  res.status(201).json(result.rows[0]);
}

export async function updateUser(req, res) {
  const userId = Number(req.params.id);
  const { name, email, role, password } = req.body;

  if (!userId) {
    return res.status(400).json({ message: 'Ogiltigt användar-id' });
  }

  if (!name || !email || !role) {
    return res.status(400).json({ message: 'Namn, e-post och roll krävs' });
  }

  if (!hasRoleAccess(role, ['chaufför'])) {
    return res.status(400).json({ message: 'Ogiltig roll' });
  }

  const existing = await query(
    'SELECT id FROM users WHERE id = $1 AND company_id = $2',
    [userId, req.user.company_id]
  );

  if (existing.rows.length === 0) {
    return res.status(404).json({ message: 'Användaren hittades inte' });
  }

  if (password && password.toString().trim().length > 0) {
    const hash = await bcrypt.hash(password.toString().trim(), 10);
    const result = await query(
      `UPDATE users
       SET name = $1,
           email = $2,
           role = $3,
           password_hash = $4
       WHERE id = $5 AND company_id = $6
       RETURNING id, name, email, role, created_at`,
      [name.trim(), email.trim().toLowerCase(), role, hash, userId, req.user.company_id]
    );
    return res.json(result.rows[0]);
  }

  const result = await query(
    `UPDATE users
     SET name = $1,
         email = $2,
         role = $3
     WHERE id = $4 AND company_id = $5
     RETURNING id, name, email, role, created_at`,
    [name.trim(), email.trim().toLowerCase(), role, userId, req.user.company_id]
  );

  return res.json(result.rows[0]);
}

export async function deleteUser(req, res) {
  const userId = Number(req.params.id);

  if (!userId) {
    return res.status(400).json({ message: 'Ogiltigt användar-id' });
  }

  if (userId === Number(req.user.id)) {
    return res.status(400).json({ message: 'Du kan inte ta bort det konto du är inloggad med' });
  }

  const existing = await query(
    'SELECT id, name FROM users WHERE id = $1 AND company_id = $2',
    [userId, req.user.company_id]
  );

  if (existing.rows.length === 0) {
    return res.status(404).json({ message: 'Användaren hittades inte' });
  }

  const usage = await query(
    `SELECT
       (SELECT COUNT(*) FROM reports WHERE company_id = $1 AND (reported_by_user_id = $2 OR assigned_to_user_id = $2)) AS reports_count,
       (SELECT COUNT(*) FROM services WHERE company_id = $1 AND (created_by_user_id = $2 OR completed_by_user_id = $2)) AS services_count,
       (SELECT COUNT(*) FROM history WHERE company_id = $1 AND performed_by_user_id = $2) AS history_count,
       (SELECT COUNT(*) FROM notifications WHERE company_id = $1 AND user_id = $2) AS notifications_count`,
    [req.user.company_id, userId]
  );

  const counts = usage.rows[0] ?? {};
  const totalUsage = [
    Number(counts.reports_count ?? 0),
    Number(counts.services_count ?? 0),
    Number(counts.history_count ?? 0),
    Number(counts.notifications_count ?? 0),
  ].reduce((sum, value) => sum + value, 0);

  if (totalUsage > 0) {
    return res.status(400).json({
      message:
        'Användaren har kopplad historik, rapporter eller notiser och kan därför inte tas bort permanent.',
    });
  }

  await query('DELETE FROM users WHERE id = $1 AND company_id = $2', [userId, req.user.company_id]);

  return res.json({ message: `${existing.rows[0].name} togs bort` });
}


function normalizeRole(value) {
  const role = (value ?? '').toString().trim().toLowerCase();
  switch (role) {
    case 'chauffor':
    case 'chaufför':
    case 'driver':
      return 'chaufför';
    case 'verkstad':
    case 'workshop':
      return 'verkstad';
    case 'arbetsledare':
    case 'admin':
    case 'manager':
      return 'arbetsledare';
    default:
      return role;
  }
}

export async function importUsersSpreadsheet(req, res) {
  if (!req.file?.buffer) {
    return res.status(400).json({ message: 'Ingen Excel- eller CSV-fil skickades med' });
  }

  const rows = parseSpreadsheetRows(req.file.buffer, req.file.originalname);
  if (rows.length === 0) {
    return res.status(400).json({ message: 'Filen innehöll inga användarrader' });
  }

  const summary = { totalRows: rows.length, created: 0, updated: 0, errors: [] };

  for (const row of rows) {
    try {
      const name = firstNonEmpty(row, ['name', 'namn', 'full_name']);
      const email = firstNonEmpty(row, ['email', 'e_post', 'epost', 'mail']).toLowerCase();
      const role = normalizeRole(firstNonEmpty(row, ['role', 'roll']));
      const password = firstNonEmpty(row, ['password', 'losenord', 'lösenord', 'temp_password']);

      if (!name || !email || !role) {
        throw new Error('Namn, e-post och roll krävs');
      }

      if (!hasRoleAccess(role, ['chaufför'])) {
        throw new Error(`Ogiltig roll: ${role}`);
      }

      const existing = await query(
        'SELECT id FROM users WHERE company_id = $1 AND LOWER(email) = $2 LIMIT 1',
        [req.user.company_id, email]
      );

      if (existing.rows.length > 0) {
        const userId = existing.rows[0].id;
        if (password) {
          const hash = await bcrypt.hash(password, 10);
          await query(
            `UPDATE users
             SET name = $1,
                 email = $2,
                 role = $3,
                 password_hash = $4
             WHERE id = $5 AND company_id = $6`,
            [name, email, role, hash, userId, req.user.company_id]
          );
        } else {
          await query(
            `UPDATE users
             SET name = $1,
                 email = $2,
                 role = $3
             WHERE id = $4 AND company_id = $5`,
            [name, email, role, userId, req.user.company_id]
          );
        }
        summary.updated += 1;
      } else {
        if (!password) {
          throw new Error('Lösenord krävs för nya användare');
        }
        const hash = await bcrypt.hash(password, 10);
        await query(
          `INSERT INTO users (company_id, name, email, password_hash, role)
           VALUES ($1, $2, $3, $4, $5)`,
          [req.user.company_id, name, email, hash, role]
        );
        summary.created += 1;
      }
    } catch (error) {
      summary.errors.push({ row: row._rowNumber, message: error.message });
    }
  }

  return res.json({
    message: `Import klar: ${summary.created} skapade, ${summary.updated} uppdaterade, ${summary.errors.length} fel`,
    ...summary,
  });
}
