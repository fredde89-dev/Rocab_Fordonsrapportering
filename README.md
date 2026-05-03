# Fordonsrapportering – Starter bundle

Detta paket innehåller en fungerande grund för:
- backend (Node.js + Express)
- databas (PostgreSQL SQL-schema + seed)
- enkel mobilapp-startstruktur (Flutter)
- enkel webbpanel-startstruktur

## Rekommenderad startordning
1. Sätt upp PostgreSQL
2. Kör SQL-filen i `database/schema/001_schema.sql`
3. Om du uppgraderar en äldre databas, kör även `database/migrations/002_upgrade_vehicle_service_model.sql`
4. Kör därefter `database/migrations/003_add_vehicle_archiving.sql` för stöd för arkivering av fordon
5. Kör därefter `database/seeds/001_seed_demo.sql` om du vill få demo-data
5. Gå till `backend/`
6. Kör `npm install`
7. Kopiera `.env.example` till `.env`
8. Starta backend med `npm run dev`

## Viktiga demo-konton
Skapas via `database/seeds/001_seed_demo.sql`

- arbetsledare@rocab.se / Test1234!
- verkstad@rocab.se / Test1234!
- chauffor@rocab.se / Test1234!

## Notering
Lösenorden ovan skapas först när seed-scriptet körs via backend-seed endpoint eller om du använder seed-filen som referens.
## Flutter / webb
- Paketet är rensat från genererade Flutter-filer som `.dart_tool/`, `build/` och `android/local.properties`.
- Kör därför `flutter pub get` efter att du packat upp projektet.
- På lokal webbkörning används backend på `http://localhost:3000`.
