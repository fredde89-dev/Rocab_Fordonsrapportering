# Backend – Fordonsrapportering

## Start
1. npm install
2. kopiera `.env.example` till `.env`
3. skapa databasen i PostgreSQL
4. kör `database/schema/001_schema.sql`
5. npm run dev

## Viktiga endpoints
- POST /api/auth/login
- GET /api/auth/me
- GET /api/vehicles
- POST /api/vehicles
- GET /api/reports
- POST /api/reports
- PATCH /api/reports/:id/status
- GET /api/services
- POST /api/services
- GET /api/vehicles/:id/history
- GET /api/notifications