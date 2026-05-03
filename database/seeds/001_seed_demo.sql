-- Kör endast om du vill ha demo-data.
-- Lösenord för alla konton nedan: Test1234!

INSERT INTO companies (name)
SELECT 'ROCAB'
WHERE NOT EXISTS (
  SELECT 1 FROM companies WHERE name = 'ROCAB'
);

INSERT INTO users (company_id, name, email, password_hash, role)
SELECT c.id, 'Arbetsledare Demo', 'arbetsledare@rocab.se', '$2a$10$jp1PImtnPG4Gjq20lmH8FOZMqVb.pj6RpkgzRYS8BUBbgHsUinnCK', 'arbetsledare'
FROM companies c
WHERE c.name = 'ROCAB'
  AND NOT EXISTS (
    SELECT 1 FROM users u WHERE u.company_id = c.id AND u.email = 'arbetsledare@rocab.se'
  );

INSERT INTO users (company_id, name, email, password_hash, role)
SELECT c.id, 'Verkstad Demo', 'verkstad@rocab.se', '$2a$10$jp1PImtnPG4Gjq20lmH8FOZMqVb.pj6RpkgzRYS8BUBbgHsUinnCK', 'verkstad'
FROM companies c
WHERE c.name = 'ROCAB'
  AND NOT EXISTS (
    SELECT 1 FROM users u WHERE u.company_id = c.id AND u.email = 'verkstad@rocab.se'
  );

INSERT INTO users (company_id, name, email, password_hash, role)
SELECT c.id, 'Chaufför Demo', 'chauffor@rocab.se', '$2a$10$jp1PImtnPG4Gjq20lmH8FOZMqVb.pj6RpkgzRYS8BUBbgHsUinnCK', 'chaufför'
FROM companies c
WHERE c.name = 'ROCAB'
  AND NOT EXISTS (
    SELECT 1 FROM users u WHERE u.company_id = c.id AND u.email = 'chauffor@rocab.se'
  );

-- Den skarpa releaseversionen seedar endast företag och demoanvändare.
-- Fordon, rapporter, service, historik och notiser läggs nu in via riktiga importer eller manuellt.
