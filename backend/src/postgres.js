import pg from 'pg';
import { config } from './config.js';

const { Pool } = pg;
let pool;

/** Devuelve el pool singleton de PostgreSQL o null si no hay DATABASE_URL. */
export function getPgPool() {
  if (!config.databaseUrl) return null;
  if (!pool) {
    pool = new Pool({
      connectionString: config.databaseUrl,
      ssl: config.databaseUrl.includes('localhost') ? false : { rejectUnauthorized: false },
      max: 10,
      idleTimeoutMillis: 30000,
    });
  }
  return pool;
}

/** Ejecuta un callback dentro de una transacción ACID (BEGIN / COMMIT / ROLLBACK). */
export async function withTransaction(fn) {
  const p = getPgPool();
  if (!p) throw new Error('DATABASE_URL no está configurada.');
  const client = await p.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}
