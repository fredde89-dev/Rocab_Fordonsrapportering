import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { query } from '../config/db.js';
import { buildPermissions } from '../utils/permissions.js';

export async function loginUser(email, password) {
  const normalizedEmail = email?.toString().trim().toLowerCase();

  if (!normalizedEmail || !password?.toString().trim()) {
    throw new Error('E-post och lösenord krävs');
  }

  const result = await query(
    `SELECT
       u.id,
       u.company_id,
       u.name,
       u.email,
       u.password_hash,
       u.role,
       c.name AS company_name
     FROM users u
     JOIN companies c ON c.id = u.company_id
     WHERE u.email = $1`,
    [normalizedEmail]
  );

  if (result.rows.length === 0) {
    throw new Error('Fel e-post eller lösenord');
  }

  const user = result.rows[0];
  const valid = await bcrypt.compare(password, user.password_hash);

  if (!valid) {
    throw new Error('Fel e-post eller lösenord');
  }

  const safeUser = {
    id: user.id,
    company_id: user.company_id,
    company_name: user.company_name,
    name: user.name,
    email: user.email,
    role: user.role,
    permissions: buildPermissions(user.role),
  };

  const token = jwt.sign(safeUser, env.jwtSecret, { expiresIn: '7d' });

  return {
    token,
    user: safeUser,
  };
}
