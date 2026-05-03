export const ROLE_LEVELS = {
  'chaufför': 1,
  'verkstad': 2,
  'arbetsledare': 3,
};

export function normalizeRole(role) {
  return (role ?? '').toString().trim().toLowerCase();
}

export function hasRoleAccess(userRole, allowedRoles = []) {
  const normalizedUserRole = normalizeRole(userRole);
  const userLevel = ROLE_LEVELS[normalizedUserRole] ?? 0;

  return allowedRoles.some((role) => {
    const requiredLevel = ROLE_LEVELS[normalizeRole(role)] ?? Number.MAX_SAFE_INTEGER;
    return userLevel >= requiredLevel;
  });
}

export function buildPermissions(role) {
  return {
    canViewVehicles: hasRoleAccess(role, ['chaufför']),
    canCreateReports: hasRoleAccess(role, ['chaufför']),
    canUploadReportImages: hasRoleAccess(role, ['chaufför']),
    canViewOwnReports: hasRoleAccess(role, ['chaufför']),
    canViewAllReports: hasRoleAccess(role, ['verkstad']),
    canAccessWorkshopBoard: hasRoleAccess(role, ['verkstad']),
    canUpdateReportStatus: hasRoleAccess(role, ['verkstad']),
    canPlanService: hasRoleAccess(role, ['verkstad']),
    canViewVehicleHistory: hasRoleAccess(role, ['verkstad']),
    canManageVehicles: hasRoleAccess(role, ['arbetsledare']),
    canManageUsers: hasRoleAccess(role, ['arbetsledare']),
    canManageSettings: hasRoleAccess(role, ['arbetsledare']),
  };
}
