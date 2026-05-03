-- Rensa operativ testdata men behåll företag och användare.
BEGIN;
DELETE FROM notifications;
DELETE FROM images;
DELETE FROM history;
DELETE FROM reports;
DELETE FROM services;
DELETE FROM vehicles;
SELECT setval(pg_get_serial_sequence('vehicles', 'id'), 1, false);
SELECT setval(pg_get_serial_sequence('reports', 'id'), 1, false);
SELECT setval(pg_get_serial_sequence('images', 'id'), 1, false);
SELECT setval(pg_get_serial_sequence('services', 'id'), 1, false);
SELECT setval(pg_get_serial_sequence('history', 'id'), 1, false);
SELECT setval(pg_get_serial_sequence('notifications', 'id'), 1, false);
COMMIT;
