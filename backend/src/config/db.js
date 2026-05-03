import pkg from 'pg';
import { env } from './env.js';

const { Pool } = pkg;

const poolConfig = env.databaseUrl
  ? {
      connectionString: env.databaseUrl,
      ssl: env.dbSsl ? { rejectUnauthorized: false } : false,
    }
  : {
      host: env.dbHost,
      port: env.dbPort,
      database: env.dbName,
      user: env.dbUser,
      password: env.dbPassword,
      ssl: env.dbSsl ? { rejectUnauthorized: false } : false,
    };

export const pool = new Pool(poolConfig);

export async function query(text, params = []) {
  return pool.query(text, params);
}
