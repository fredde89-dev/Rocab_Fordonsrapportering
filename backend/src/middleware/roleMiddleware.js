import { hasRoleAccess } from '../utils/permissions.js';

export function requireRoles(...roles) {
  return (req, res, next) => {
    if (!req.user || !hasRoleAccess(req.user.role, roles)) {
      return res.status(403).json({ message: 'Du saknar behörighet' });
    }
    next();
  };
}
