import dotenv from 'dotenv';
dotenv.config();

function normalizeOrigin(value) {
  return (value || '').trim().replace(/\/+$/, '').toLowerCase();
}

function parseAllowedOrigins(value) {
  if (!value || !value.trim()) return [];
  return value
    .split(',')
    .map((item) => normalizeOrigin(item))
    .filter(Boolean);
}

function parseBoolean(value, defaultValue = false) {
  if (value === undefined || value === null || value === '') return defaultValue;
  return ['1', 'true', 'yes', 'on'].includes(String(value).trim().toLowerCase());
}

export const env = {
  port: Number(process.env.PORT || 3000),

  // Render + Supabase rekommenderas att använda DATABASE_URL.
  databaseUrl: process.env.DATABASE_URL || '',
  dbSsl: parseBoolean(process.env.DB_SSL, Boolean(process.env.DATABASE_URL)),

  // Legacy/lokal PostgreSQL-konfiguration. Används bara om DATABASE_URL saknas.
  dbHost: process.env.DB_HOST || 'localhost',
  dbPort: Number(process.env.DB_PORT || 5432),
  dbName: process.env.DB_NAME || 'fordonsrapportering',
  dbUser: process.env.DB_USER || 'postgres',
  dbPassword: process.env.DB_PASSWORD || '',

  jwtSecret: process.env.JWT_SECRET || 'dev-secret-change-me',
  uploadDir: process.env.UPLOAD_DIR || 'uploads',
  allowedOrigins: parseAllowedOrigins(process.env.ALLOWED_ORIGINS),

  // Supabase Storage. Behåll GCS_* bara som fallback-namn vid övergång.
  supabaseUrl: process.env.SUPABASE_URL || '',
  supabaseServiceRoleKey: process.env.SUPABASE_SERVICE_ROLE_KEY || '',
  supabaseStorageBucket:
    process.env.SUPABASE_STORAGE_BUCKET || process.env.STORAGE_BUCKET || 'vehicle-reports',
};
