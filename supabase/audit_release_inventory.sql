-- Read-only release inventory. Run in the intended Supabase project's SQL editor.
-- Every statement is a SELECT; this script does not modify database objects or data.

-- Tables and row-level security state.
SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  CASE c.relkind
    WHEN 'r' THEN 'table'
    WHEN 'p' THEN 'partitioned table'
  END AS object_type,
  pg_get_userbyid(c.relowner) AS owner,
  c.relrowsecurity AS rls_enabled,
  c.relforcerowsecurity AS rls_forced
FROM pg_class AS c
JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE c.relkind IN ('r', 'p')
  AND n.nspname <> 'information_schema'
  AND n.nspname NOT LIKE 'pg\_%' ESCAPE '\'
ORDER BY n.nspname, c.relname;

-- RLS policies, including the USING and WITH CHECK expressions.
SELECT
  schemaname AS schema_name,
  tablename AS table_name,
  policyname AS policy_name,
  permissive,
  roles,
  cmd AS command,
  qual AS using_expression,
  with_check AS check_expression
FROM pg_policies
WHERE schemaname <> 'information_schema'
  AND schemaname NOT LIKE 'pg\_%' ESCAPE '\'
ORDER BY schemaname, tablename, policyname;

-- User-defined functions and procedures (definitions are not included).
SELECT
  n.nspname AS schema_name,
  p.proname AS routine_name,
  CASE p.prokind WHEN 'p' THEN 'procedure' ELSE 'function' END AS routine_type,
  pg_get_function_identity_arguments(p.oid) AS arguments,
  pg_get_function_result(p.oid) AS result_type,
  l.lanname AS language,
  p.prosecdef AS security_definer,
  p.proconfig AS configuration
FROM pg_proc AS p
JOIN pg_namespace AS n ON n.oid = p.pronamespace
JOIN pg_language AS l ON l.oid = p.prolang
WHERE p.prokind IN ('f', 'p')
  AND n.nspname <> 'information_schema'
  AND n.nspname NOT LIKE 'pg\_%' ESCAPE '\'
ORDER BY n.nspname, p.proname, arguments;

-- Non-internal triggers and their definitions.
SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  t.tgname AS trigger_name,
  pg_get_userbyid(c.relowner) AS table_owner,
  CASE t.tgenabled
    WHEN 'O' THEN 'enabled'
    WHEN 'D' THEN 'disabled'
    WHEN 'R' THEN 'replica'
    WHEN 'A' THEN 'always'
  END AS enabled_state,
  pg_get_triggerdef(t.oid, true) AS trigger_definition
FROM pg_trigger AS t
JOIN pg_class AS c ON c.oid = t.tgrelid
JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE NOT t.tgisinternal
  AND n.nspname <> 'information_schema'
  AND n.nspname NOT LIKE 'pg\_%' ESCAPE '\'
ORDER BY n.nspname, c.relname, t.tgname;

-- Table-level grants.
SELECT
  table_schema AS schema_name,
  table_name AS object_name,
  grantee,
  privilege_type,
  is_grantable
FROM information_schema.table_privileges
WHERE table_schema <> 'information_schema'
  AND table_schema NOT LIKE 'pg\_%' ESCAPE '\'
ORDER BY table_schema, table_name, grantee, privilege_type;

-- Column-level grants.
SELECT
  table_schema AS schema_name,
  table_name AS object_name,
  column_name,
  grantee,
  privilege_type,
  is_grantable
FROM information_schema.column_privileges
WHERE table_schema <> 'information_schema'
  AND table_schema NOT LIKE 'pg\_%' ESCAPE '\'
ORDER BY table_schema, table_name, column_name, grantee, privilege_type;

-- Function/procedure grants.
SELECT
  specific_schema AS schema_name,
  routine_name AS object_name,
  grantee,
  privilege_type,
  is_grantable
FROM information_schema.routine_privileges
WHERE specific_schema <> 'information_schema'
  AND specific_schema NOT LIKE 'pg\_%' ESCAPE '\'
ORDER BY specific_schema, routine_name, grantee, privilege_type;

-- Schema-level grants.
SELECT
  schema_name,
  schema_name AS object_name,
  grantee,
  privilege_type,
  is_grantable
FROM information_schema.schema_privileges
WHERE schema_name <> 'information_schema'
  AND schema_name NOT LIKE 'pg\_%' ESCAPE '\'
ORDER BY schema_name, grantee, privilege_type;
