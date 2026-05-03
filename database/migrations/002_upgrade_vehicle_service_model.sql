ALTER TABLE users
  DROP CONSTRAINT IF EXISTS users_email_key;

ALTER TABLE vehicles
  DROP CONSTRAINT IF EXISTS vehicles_registration_number_key;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'users_company_email_key'
  ) THEN
    ALTER TABLE users
      ADD CONSTRAINT users_company_email_key UNIQUE (company_id, email);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'vehicles_company_registration_key'
  ) THEN
    ALTER TABLE vehicles
      ADD CONSTRAINT vehicles_company_registration_key UNIQUE (company_id, registration_number);
  END IF;
END $$;

ALTER TABLE vehicles
  ADD COLUMN IF NOT EXISTS vin VARCHAR(100),
  ADD COLUMN IF NOT EXISTS notes TEXT;

ALTER TABLE services
  ALTER COLUMN date DROP NOT NULL;

ALTER TABLE services
  ADD COLUMN IF NOT EXISTS title VARCHAR(255),
  ADD COLUMN IF NOT EXISTS trigger_type VARCHAR(50) NOT NULL DEFAULT 'date',
  ADD COLUMN IF NOT EXISTS due_kilometer INTEGER,
  ADD COLUMN IF NOT EXISTS due_operating_hours INTEGER,
  ADD COLUMN IF NOT EXISTS status VARCHAR(50) NOT NULL DEFAULT 'planned',
  ADD COLUMN IF NOT EXISTS completed_comment TEXT,
  ADD COLUMN IF NOT EXISTS completed_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS completed_by_name VARCHAR(255),
  ADD COLUMN IF NOT EXISTS completed_at TIMESTAMP;

UPDATE services
SET title = COALESCE(title, CASE type
  WHEN 'service' THEN 'Planerad service'
  WHEN 'inspection' THEN 'Besiktning'
  WHEN 'workshop' THEN 'Verkstadsbesök'
  WHEN 'repair' THEN 'Planerad reparation'
  ELSE 'Övrig åtgärd'
END);

UPDATE services
SET status = COALESCE(status, 'planned');

UPDATE services
SET trigger_type = CASE
  WHEN trigger_type IS NULL OR trigger_type = '' THEN 'date'
  ELSE trigger_type
END;

ALTER TABLE services
  ALTER COLUMN title SET NOT NULL;

ALTER TABLE services
  DROP CONSTRAINT IF EXISTS services_trigger_type_check;
ALTER TABLE services
  ADD CONSTRAINT services_trigger_type_check CHECK (trigger_type IN ('date','kilometer','operating_hours'));

ALTER TABLE services
  DROP CONSTRAINT IF EXISTS services_status_check;
ALTER TABLE services
  ADD CONSTRAINT services_status_check CHECK (status IN ('planned','done','cancelled'));

ALTER TABLE services
  DROP CONSTRAINT IF EXISTS services_due_target_check;
ALTER TABLE services
  ADD CONSTRAINT services_due_target_check CHECK (
    (trigger_type = 'date' AND date IS NOT NULL)
    OR (trigger_type = 'kilometer' AND due_kilometer IS NOT NULL)
    OR (trigger_type = 'operating_hours' AND due_operating_hours IS NOT NULL)
  );
