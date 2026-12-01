import 'dotenv/config';
import fs from 'node:fs/promises';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { createClient } from 'redis';
import pg from 'pg';

const execFileAsync = promisify(execFile);
const BACKUP_ROOT = path.resolve('backups');

async function backupPostgres(dir) {
  const dbUrl = process.env.DATABASE_URL;
  if (!dbUrl) {
    console.log('⚠️  DATABASE_URL no definida; omitiendo respaldo de PostgreSQL.');
    return;
  }
  const sqlFile = path.join(dir, 'postgres_backup.sql');
  try {
    await execFileAsync('pg_dump', ['--no-owner', '--no-acl', dbUrl, '-f', sqlFile]);
    console.log('✅ Respaldo PostgreSQL (pg_dump):', sqlFile);
  } catch {
    // Fallback portable en JSON si pg_dump no está instalado en el PATH
    const pool = new pg.Pool({ connectionString: dbUrl, ssl: { rejectUnauthorized: false } });
    const tables = ['walkers_pg', 'dogs', 'walk_audit_log'];
    const dump = {};
    for (const t of tables) {
      const { rows } = await pool.query(`SELECT * FROM ${t}`);
      dump[t] = rows;
    }
    await pool.end();
    const jsonFile = path.join(dir, 'postgres_backup.json');
    await fs.writeFile(jsonFile, JSON.stringify(dump, null, 2));
    console.log('✅ Respaldo PostgreSQL (JSON portable):', jsonFile);
  }
}

async function backupRedis(dir) {
  const redisUrl = process.env.REDIS_URL;
  if (!redisUrl) {
    console.log('⚠️  REDIS_URL no definida; omitiendo respaldo de Redis.');
    return;
  }
  const client = createClient({ url: redisUrl });
  await client.connect();
  const data = {};
  for await (const key of client.scanIterator({ MATCH: 'paseo:*', COUNT: 100 })) {
    const type = await client.type(key);
    const ttl = await client.ttl(key);
    let value = null;
    if (type === 'string') value = await client.get(key);
    else if (type === 'hash') value = await client.hGetAll(key);
    else if (type === 'set') value = await client.sMembers(key);
    else if (type === 'zset') value = await client.zRangeWithScores(key, 0, -1);
    data[key] = { type, ttl, value };
  }
  await client.quit();
  const redisFile = path.join(dir, 'redis_backup.json');
  await fs.writeFile(redisFile, JSON.stringify(data, null, 2));
  console.log(`✅ Respaldo Redis (${Object.keys(data).length} claves):`, redisFile);
}

async function main() {
  const stamp = new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19);
  const dir = path.join(BACKUP_ROOT, `backup_${stamp}`);
  await fs.mkdir(dir, { recursive: true });
  await backupPostgres(dir);
  await backupRedis(dir);
  console.log('🎉 Respaldo remoto completado en:', dir);
}

main().catch((err) => {
  console.error('❌ Error en respaldo:', err.message);
  process.exit(1);
});
