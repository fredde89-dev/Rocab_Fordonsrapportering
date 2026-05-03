# Roll- och behörighetsmatris – Fordonsrapportering

## Roller
- **Chaufför** = grundnivå
- **Verkstad** = kan allt chaufför kan
- **Arbetsledare** = kan allt verkstad kan och har adminansvar

## Mobilapp
| Funktion / sida | Chaufför | Verkstad | Arbetsledare |
|---|---:|---:|---:|
| Logga in | Ja | Ja | Ja |
| Se fordonslista | Ja | Ja | Ja |
| Se fordonsdetalj | Ja | Ja | Ja |
| Rapportera fel | Ja | Ja | Ja |
| Se egna rapporter | Ja | Ja | Ja |
| Se verkstadstavla | Nej | Ja | Ja |
| Se alla rapporter | Nej | Ja | Ja |
| Ändra rapportstatus | Nej | Ja | Ja |
| Planera service | Nej | Ja | Ja |
| Se historik per fordon | Nej | Ja | Ja |
| Skapa användare | Nej | Nej | Ja |
| Lägga till / ändra fordon | Nej | Nej | Ja |
| Systeminställningar | Nej | Nej | Ja |

## Backend / API
| Endpoint | Chaufför | Verkstad | Arbetsledare |
|---|---:|---:|---:|
| `POST /api/auth/login` | Ja | Ja | Ja |
| `GET /api/auth/me` | Ja | Ja | Ja |
| `GET /api/vehicles` | Ja | Ja | Ja |
| `GET /api/vehicles/:id` | Ja | Ja | Ja |
| `GET /api/vehicles/:id/history` | Nej | Ja | Ja |
| `POST /api/vehicles` | Nej | Nej | Ja |
| `PATCH /api/vehicles/:id` | Nej | Nej | Ja |
| `GET /api/reports/my` | Ja | Ja | Ja |
| `POST /api/reports` | Ja | Ja | Ja |
| `POST /api/reports/:id/images` | Ja* | Ja | Ja |
| `GET /api/reports` | Nej | Ja | Ja |
| `GET /api/reports/:id` | Egna | Ja | Ja |
| `PATCH /api/reports/:id/status` | Nej | Ja | Ja |
| `GET /api/services` | Nej | Ja | Ja |
| `POST /api/services` | Nej | Ja | Ja |
| `GET /api/users` | Nej | Nej | Ja |
| `POST /api/users` | Nej | Nej | Ja |

\* Chaufför får ladda upp bild till egen rapport.

## Statusflöde för rapport
- `new` = ny felrapport
- `in_progress` = verkstad arbetar med ärendet
- `waiting_parts` = väntar delar
- `done` = klart

## Viktigt i koden
- Behörigheter är **hierarkiska** i backend.
- Arbetsledare behandlas som högsta behörighet och täcker även adminansvar.
- `/api/auth/me` returnerar nu även ett `permissions`-objekt som frontend kan använda för att visa eller dölja funktioner.
