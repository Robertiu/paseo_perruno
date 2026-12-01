-- ============================================================================
-- Paseo Perruno - Esquema Relacional (PostgreSQL)
-- Complementa la base NoSQL (Redis) con integridad referencial,
-- registro de mascotas (dogs) y auditoría formal de paseos.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS walkers_pg (
    id          TEXT PRIMARY KEY,
    name        VARCHAR(80) NOT NULL UNIQUE,
    version     INT NOT NULL DEFAULT 1,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS dogs (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    walker_id   TEXT NOT NULL REFERENCES walkers_pg(id) ON DELETE CASCADE,
    name        VARCHAR(60) NOT NULL,
    breed       VARCHAR(60) DEFAULT 'Mestizo',
    weight_kg   NUMERIC(5,2) CHECK (weight_kg IS NULL OR weight_kg > 0),
    notes       TEXT DEFAULT '',
    version     INT NOT NULL DEFAULT 1,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS walk_audit_log (
    id               BIGSERIAL PRIMARY KEY,
    walk_id          TEXT NOT NULL,
    walker_id        TEXT NOT NULL REFERENCES walkers_pg(id) ON DELETE CASCADE,
    dog_id           UUID REFERENCES dogs(id) ON DELETE SET NULL,
    action           VARCHAR(20) NOT NULL CHECK (action IN ('CREATE', 'UPDATE', 'DELETE')),
    duration_minutes INT CHECK (duration_minutes IS NULL OR duration_minutes >= 0),
    xp_earned        INT DEFAULT 0,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Índices para consultas eficientes por paseador y fecha
CREATE INDEX IF NOT EXISTS idx_dogs_walker_id ON dogs(walker_id);
CREATE INDEX IF NOT EXISTS idx_audit_walker_date ON walk_audit_log(walker_id, created_at DESC);
