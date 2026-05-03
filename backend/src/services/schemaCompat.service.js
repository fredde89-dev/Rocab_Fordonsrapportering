import { query } from '../config/db.js';

export async function ensureSchemaCompatibility() {
  await query(`
    ALTER TABLE vehicles
      ADD COLUMN IF NOT EXISTS axle_1_serial VARCHAR(100),
      ADD COLUMN IF NOT EXISTS axle_2_serial VARCHAR(100),
      ADD COLUMN IF NOT EXISTS axle_3_serial VARCHAR(100),
      ADD COLUMN IF NOT EXISTS axle_4_serial VARCHAR(100),
      ADD COLUMN IF NOT EXISTS axle_5_serial VARCHAR(100)
  `);
}
