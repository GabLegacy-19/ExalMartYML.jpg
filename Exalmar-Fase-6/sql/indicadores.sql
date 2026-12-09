BEGIN;

SELECT 'CREATE ROLE grafana_exalmar_dev LOGIN'
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'grafana_exalmar_dev')
\gexec

ALTER ROLE grafana_exalmar_dev PASSWORD :'monitor_password';
ALTER ROLE grafana_exalmar_dev SET default_transaction_read_only = on;
ALTER ROLE grafana_exalmar_dev SET statement_timeout = '5s';

SELECT format('GRANT CONNECT ON DATABASE %I TO grafana_exalmar_dev', current_database())
\gexec

CREATE SCHEMA IF NOT EXISTS exalmar_observabilidad;
REVOKE ALL ON SCHEMA exalmar_observabilidad FROM PUBLIC;
GRANT USAGE ON SCHEMA exalmar_observabilidad TO grafana_exalmar_dev;

CREATE OR REPLACE VIEW exalmar_observabilidad.resumen AS
SELECT
    (SELECT count(*) FROM public.sale_order
      WHERE state = 'sale'
        AND date_order > (now() AT TIME ZONE 'UTC') - interval '1 hour'
        AND date_order <= (now() AT TIME ZONE 'UTC')) AS pedidos_ultima_hora,
    (SELECT count(*) FROM (
        SELECT create_uid AS usuario FROM public.res_users_log
          WHERE create_date > (now() AT TIME ZONE 'UTC') - interval '1 hour'
            AND create_date <= (now() AT TIME ZONE 'UTC')
            AND create_uid IS NOT NULL
        UNION
        SELECT user_id AS usuario FROM public.bus_presence
          WHERE last_presence > (now() AT TIME ZONE 'UTC') - interval '1 hour'
            AND last_presence <= (now() AT TIME ZONE 'UTC')
            AND user_id IS NOT NULL
    ) AS actividad) AS usuarios_activos_ultima_hora;

GRANT SELECT ON exalmar_observabilidad.resumen TO grafana_exalmar_dev;
COMMIT;
