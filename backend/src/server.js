import app from './app.js';
import { env } from './config/env.js';
import { ensureSchemaCompatibility } from './services/schemaCompat.service.js';

async function startServer() {
  try {
    await ensureSchemaCompatibility();
    app.listen(env.port, () => {
      console.log(`Fordonsrapportering backend kör på port ${env.port}`);
    });
  } catch (error) {
    console.error('Kunde inte starta backend:', error);
    process.exit(1);
  }
}

await startServer();
