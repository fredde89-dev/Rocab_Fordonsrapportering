import { loginUser } from '../services/auth.service.js';
import { buildPermissions } from '../utils/permissions.js';

export async function login(req, res) {
  try {
    const { email, password } = req.body;
    const data = await loginUser(email, password);
    res.json(data);
  } catch (error) {
    const message = error.message || 'Login misslyckades';
    const statusCode = message === 'E-post och lösenord krävs' ? 400 : 401;
    res.status(statusCode).json({ message });
  }
}

export async function me(req, res) {
  res.json({
    user: {
      ...req.user,
      permissions: buildPermissions(req.user.role),
    },
  });
}
