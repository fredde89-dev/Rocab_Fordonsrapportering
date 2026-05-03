CREATE TABLE IF NOT EXISTS companies (
  id SERIAL PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  company_id INTEGER NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  name VARCHAR(255) NOT NULL,
  email VARCHAR(255) NOT NULL,
  password_hash TEXT NOT NULL,
  role VARCHAR(50) NOT NULL CHECK (role IN ('chaufför','verkstad','arbetsledare')),
  created_at TIMESTAMP DEFAULT NOW(),
  UNIQUE (company_id, email)
);

CREATE TABLE IF NOT EXISTS vehicles (
  id SERIAL PRIMARY KEY,
  company_id INTEGER NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  vehicle_id VARCHAR(100) NOT NULL,
  registration_number VARCHAR(50) NOT NULL,
  brand VARCHAR(100) NOT NULL,
  model VARCHAR(100) NOT NULL,
  year INTEGER,
  type VARCHAR(50) NOT NULL CHECK (type IN ('lastbil','släp','maskin','personbil','lastväxlarflak','redskap')),
  kilometer INTEGER DEFAULT 0,
  operating_hours INTEGER,
  vin VARCHAR(100),
  notes TEXT,
  axle_1_serial VARCHAR(100),
  axle_2_serial VARCHAR(100),
  axle_3_serial VARCHAR(100),
  axle_4_serial VARCHAR(100),
  axle_5_serial VARCHAR(100),
  status VARCHAR(50) NOT NULL DEFAULT 'ok' CHECK (status IN ('ok','fault','service','workshop','do_not_use')),
  archived_at TIMESTAMP,
  archived_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  UNIQUE (company_id, registration_number)
);

CREATE TABLE IF NOT EXISTS reports (
  id SERIAL PRIMARY KEY,
  company_id INTEGER NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  reported_by_user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  reported_by_name VARCHAR(255) NOT NULL,
  reported_by_role VARCHAR(50) NOT NULL CHECK (reported_by_role IN ('chaufför','verkstad','arbetsledare')),
  category VARCHAR(50) NOT NULL CHECK (category IN ('motor','bromsar','däck','belysning','hydraulik','kaross','elektriskt','övrigt')),
  description TEXT NOT NULL,
  status VARCHAR(50) NOT NULL DEFAULT 'new' CHECK (status IN ('new','in_progress','waiting_parts','done')),
  assigned_to_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  assigned_to_name VARCHAR(255),
  fix_description TEXT,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  fixed_at TIMESTAMP
);

CREATE TABLE IF NOT EXISTS images (
  id SERIAL PRIMARY KEY,
  report_id INTEGER NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
  image_url TEXT NOT NULL,
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS services (
  id SERIAL PRIMARY KEY,
  company_id INTEGER NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  title VARCHAR(255) NOT NULL DEFAULT 'Planerad service',
  type VARCHAR(50) NOT NULL CHECK (type IN ('service','inspection','workshop','repair','other')),
  trigger_type VARCHAR(50) NOT NULL DEFAULT 'date' CHECK (trigger_type IN ('date','kilometer','operating_hours')),
  date DATE,
  due_kilometer INTEGER,
  due_operating_hours INTEGER,
  status VARCHAR(50) NOT NULL DEFAULT 'planned' CHECK (status IN ('planned','done','cancelled')),
  comment TEXT,
  completed_comment TEXT,
  created_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_by_name VARCHAR(255),
  completed_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  completed_by_name VARCHAR(255),
  completed_at TIMESTAMP,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  CHECK (
    (trigger_type = 'date' AND date IS NOT NULL)
    OR (trigger_type = 'kilometer' AND due_kilometer IS NOT NULL)
    OR (trigger_type = 'operating_hours' AND due_operating_hours IS NOT NULL)
  )
);

CREATE TABLE IF NOT EXISTS history (
  id SERIAL PRIMARY KEY,
  company_id INTEGER NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  report_id INTEGER REFERENCES reports(id) ON DELETE SET NULL,
  service_id INTEGER REFERENCES services(id) ON DELETE SET NULL,
  event_type VARCHAR(50) NOT NULL,
  title VARCHAR(255) NOT NULL,
  description TEXT,
  performed_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  performed_by_name VARCHAR(255),
  performed_by_role VARCHAR(50),
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS notifications (
  id SERIAL PRIMARY KEY,
  company_id INTEGER NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title VARCHAR(255) NOT NULL,
  message TEXT NOT NULL,
  type VARCHAR(50) NOT NULL,
  read_status BOOLEAN NOT NULL DEFAULT FALSE,
  related_report_id INTEGER REFERENCES reports(id) ON DELETE SET NULL,
  related_vehicle_id INTEGER REFERENCES vehicles(id) ON DELETE SET NULL,
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_company_email ON users(company_id, email);
CREATE INDEX IF NOT EXISTS idx_vehicles_company_registration ON vehicles(company_id, registration_number);
CREATE INDEX IF NOT EXISTS idx_vehicles_company_id ON vehicles(company_id);
CREATE INDEX IF NOT EXISTS idx_reports_vehicle_id ON reports(vehicle_id);
CREATE INDEX IF NOT EXISTS idx_reports_status ON reports(status);
CREATE INDEX IF NOT EXISTS idx_services_vehicle_id ON services(vehicle_id);
CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON notifications(user_id);
