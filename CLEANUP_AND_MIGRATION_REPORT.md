# Rensning och migrering

## Behålls

- `backend/` - Node.js/Express API
- `database/` - schema, migrationer och seed
- `mobile_app_full/` - Flutter-källkod för mobil/webb
- `firebase.json` - kan användas om frontenden fortsatt hostas på Firebase
- `render.yaml` - föreslagen Render-konfiguration

## Borttaget

- Git-/IDE-cache: `.git`, `.firebase`, `.vs`, `.vscode`
- Installerade paket: `backend/node_modules`
- Genererade Flutter-mappar: `build`, `.dart_tool`
- Desktopplattformar för Flutter: `windows`, `linux`, `macos`
- Google Cloud hemlighetsfil: `backend/env.yaml`
- Irrelevanta Visual Studio-/extensionstubbar

## Kodändringar

- Backend stödjer nu `DATABASE_URL` + `DB_SSL=true` för Supabase PostgreSQL.
- Google Cloud Storage-koden är ersatt med Supabase Storage via `@supabase/supabase-js`.
- Flutter standard-API pekar inte längre på gammal Cloud Run-adress. Använd helst `--dart-define=API_BASE_URL=...` vid build.

## Kräver manuell kontroll

- Supabase bucket behöver skapas manuellt.
- Gamla bilder från Google Cloud Storage behöver laddas upp till Supabase Storage.
- Om gamla bild-URL:er finns i databasen måste de uppdateras eller hanteras med redirect/migreringsscript.
- Riktiga produktionshemligheter ska läggas i Render, inte i kod.
