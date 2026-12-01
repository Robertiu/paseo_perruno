import { getPgPool, withTransaction } from '../postgres.js';
import { HttpError } from '../errors.js';

function requirePool() {
  const pool = getPgPool();
  if (!pool) throw new HttpError(503, 'Base relacional (PostgreSQL) no configurada.');
  return pool;
}

/** Sincroniza el paseador en PostgreSQL de forma idempotente. */
export async function ensureWalkerPg(client, walkerId, name = 'Paseador') {
  await client.query(
    `INSERT INTO walkers_pg (id, name) VALUES ($1, $2)
     ON CONFLICT (id) DO NOTHING`,
    [walkerId, name]
  );
}

/** Lista las mascotas del paseador. */
export async function listDogs(walkerId) {
  const pool = requirePool();
  const { rows } = await pool.query(
    `SELECT id, walker_id, name, breed, weight_kg, notes, version, created_at, updated_at
     FROM dogs WHERE walker_id = $1 ORDER BY created_at DESC`,
    [walkerId]
  );
  return rows;
}

/** Registra una nueva mascota dentro de una transacción. */
export async function createDog(walkerId, walkerName, { name, breed, weightKg, notes }) {
  if (!name || !String(name).trim()) {
    throw new HttpError(400, 'El nombre del perro es obligatorio.');
  }
  return withTransaction(async (client) => {
    await ensureWalkerPg(client, walkerId, walkerName);
    const { rows } = await client.query(
      `INSERT INTO dogs (walker_id, name, breed, weight_kg, notes)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id, walker_id, name, breed, weight_kg, notes, version, created_at, updated_at`,
      [walkerId, String(name).trim(), breed || 'Mestizo', weightKg ?? null, notes ?? '']
    );
    return rows[0];
  });
}

/**
 * Actualiza una mascota usando bloqueo pesimista (SELECT ... FOR UPDATE)
 * y control de concurrencia optimista (version).
 */
export async function updateDog(walkerId, dogId, { name, breed, weightKg, notes, expectedVersion }) {
  return withTransaction(async (client) => {
    const { rows: current } = await client.query(
      `SELECT id, version FROM dogs WHERE id = $1 AND walker_id = $2 FOR UPDATE`,
      [dogId, walkerId]
    );
    if (!current.length) throw new HttpError(404, 'Mascota no encontrada.');
    if (expectedVersion !== undefined && Number(expectedVersion) !== current[0].version) {
      throw new HttpError(409, 'Conflicto de concurrencia: el registro fue modificado por otro usuario.');
    }

    const { rows } = await client.query(
      `UPDATE dogs
       SET name = COALESCE($1, name),
           breed = COALESCE($2, breed),
           weight_kg = COALESCE($3, weight_kg),
           notes = COALESCE($4, notes),
           version = version + 1,
           updated_at = NOW()
       WHERE id = $5 AND walker_id = $6
       RETURNING id, walker_id, name, breed, weight_kg, notes, version, created_at, updated_at`,
      [name ?? null, breed ?? null, weightKg ?? null, notes ?? null, dogId, walkerId]
    );
    return rows[0];
  });
}

/** Elimina una mascota dentro de una transacción. */
export async function deleteDog(walkerId, dogId) {
  return withTransaction(async (client) => {
    const { rowCount } = await client.query(
      `DELETE FROM dogs WHERE id = $1 AND walker_id = $2`,
      [dogId, walkerId]
    );
    if (!rowCount) throw new HttpError(404, 'Mascota no encontrada.');
  });
}

/** Registra un evento en la bitácora relacional de auditoría. */
export async function logWalkAudit({ walkId, walkerId, walkerName, action, durationMinutes = null, xpEarned = 0 }) {
  const pool = getPgPool();
  if (!pool) return;
  await withTransaction(async (client) => {
    await ensureWalkerPg(client, walkerId, walkerName);
    await client.query(
      `INSERT INTO walk_audit_log (walk_id, walker_id, action, duration_minutes, xp_earned)
       VALUES ($1, $2, $3, $4, $5)`,
      [walkId, walkerId, action, durationMinutes, xpEarned]
    );
  });
}

/** Consulta la bitácora de auditoría del paseador. */
export async function listAuditLogs(walkerId) {
  const pool = requirePool();
  const { rows } = await pool.query(
    `SELECT id, walk_id, action, duration_minutes, xp_earned, created_at
     FROM walk_audit_log WHERE walker_id = $1 ORDER BY created_at DESC LIMIT 50`,
    [walkerId]
  );
  return rows;
}
