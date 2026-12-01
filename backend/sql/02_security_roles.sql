-- ============================================================================
-- Paseo Perruno - Seguridad: Roles, Usuarios y Privilegios (PostgreSQL)
-- Principio de mínimo privilegio.
-- Nota: En servicios gestionados (Neon/Supabase) el superusuario crea los roles;
-- ajusta las contraseñas antes de ejecutar en producción.
-- ============================================================================

-- 1. Rol de solo lectura (para reportes, auditoría y respaldos)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'paseo_readonly') THEN
        CREATE ROLE paseo_readonly NOLOGIN;
    END IF;
END $$;

GRANT USAGE ON SCHEMA public TO paseo_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO paseo_readonly;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO paseo_readonly;

-- 2. Rol de aplicación (lectura/escritura sobre tablas del sistema, sin DDL)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'paseo_app_role') THEN
        CREATE ROLE paseo_app_role NOLOGIN;
    END IF;
END $$;

GRANT USAGE ON SCHEMA public TO paseo_app_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO paseo_app_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO paseo_app_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO paseo_app_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE, SELECT ON SEQUENCES TO paseo_app_role;

-- 3. Usuarios con login asignados a cada rol
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_backend_user') THEN
        CREATE USER app_backend_user WITH PASSWORD 'Cambiar_Password_App_2026!';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'backup_auditor_user') THEN
        CREATE USER backup_auditor_user WITH PASSWORD 'Cambiar_Password_Backup_2026!';
    END IF;
END $$;

GRANT paseo_app_role TO app_backend_user;
GRANT paseo_readonly TO backup_auditor_user;
