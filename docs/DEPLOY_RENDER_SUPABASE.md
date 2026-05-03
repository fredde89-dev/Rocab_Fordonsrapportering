# Deploy: Render + Supabase

Detta projekt är rensat från Google Cloud-specifik drift och förberett för:

- **Render**: Node.js/Express-backend
- **Supabase**: PostgreSQL + Storage
- **Firebase Hosting/Vercel/Render Static**: Flutter web/frontenden

## 1. Supabase

1. Skapa ett Supabase-projekt.
2. Skapa en Storage bucket, till exempel `vehicle-reports`.
3. Om bilder ska visas direkt via URL: gör bucket public. Annars behöver backend byggas ut med signerade URL:er.
4. Importera databasen:

```bash
psql "DIN_SUPABASE_DATABASE_URL" < database/schema/001_schema.sql
psql "DIN_SUPABASE_DATABASE_URL" < database/migrations/002_upgrade_vehicle_service_model.sql
psql "DIN_SUPABASE_DATABASE_URL" < database/migrations/003_add_vehicle_archiving.sql
psql "DIN_SUPABASE_DATABASE_URL" < database/migrations/004_add_trailer_axle_serials.sql
```

Om du har riktig export från Google Cloud SQL använder du den istället för seed/demo-data:

```bash
psql "DIN_SUPABASE_DATABASE_URL" < database/backup-fordonsrapportering.sql
```

## 2. Render backend

Skapa en Web Service i Render:

- Root directory: `backend`
- Build command: `npm install`
- Start command: `npm start`
- Health check path: `/health`

Lägg in miljövariabler från `backend/.env.example`.

Viktigast:

```env
DATABASE_URL=postgresql://...
DB_SSL=true
JWT_SECRET=nytt-langt-hemligt-varde
SUPABASE_URL=https://xxxx.supabase.co
SUPABASE_SERVICE_ROLE_KEY=...
SUPABASE_STORAGE_BUCKET=vehicle-reports
ALLOWED_ORIGINS=https://din-frontend-url
```

Återanvänd inte gamla Google Cloud-lösenord eller JWT-secret som råkat exponeras.

## 3. Flutter web

Bygg webben mot Render-backenden:

```bash
cd mobile_app_full
flutter pub get
flutter build web --release --dart-define=API_BASE_URL=https://DIN-RENDER-URL.onrender.com
```

Publicera `mobile_app_full/build/web` till Firebase Hosting, Vercel, Netlify eller Render Static Site.

## 4. Rensning som gjorts

Borttaget från paketet:

- `.git`, `.firebase`, `.vs`, `.vscode`
- `backend/node_modules`
- `backend/env.yaml` med gamla hemligheter
- Flutter `build`, `.dart_tool`, Windows/Linux/macOS-plattformsmappar
- äldre Visual Studio-/extensionstubbar som inte behövs för appdrift

Behållet:

- `backend`
- `database`
- `mobile_app_full` med Android/iOS/Web/källkod
- `docs`
- `firebase.json` för eventuell fortsatt Firebase Hosting
- `render.yaml`
