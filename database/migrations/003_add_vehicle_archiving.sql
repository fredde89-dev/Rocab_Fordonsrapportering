ALTER TABLE vehicles
  ADD COLUMN IF NOT EXISTS archived_at TIMESTAMP;

ALTER TABLE vehicles
  ADD COLUMN IF NOT EXISTS archived_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_vehicles_company_archived_at ON vehicles(company_id, archived_at);
