CREATE SCHEMA IF NOT EXISTS bl_cl;
CREATE SEQUENCE IF NOT EXISTS bl_cl.seq_log_etl START WITH 1;
CREATE TABLE IF NOT EXISTS bl_cl.log_etl (
log_id BIGINT NOT NULL DEFAULT nextval('bl_cl.seq_log_etl'),
log_datetime TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
procedure_name VARCHAR(100) NOT NULL,
rows_affected INT NOT NULL,
log_message TEXT NOT NULL,
CONSTRAINT pk_log_etl PRIMARY KEY (log_id)
);
CREATE OR REPLACE PROCEDURE bl_cl.proc_insert_log(
p_procedure_name VARCHAR(100),
p_rows_affected INT,
p_log_message TEXT
)
LANGUAGE plpgsql
AS $$
BEGIN
INSERT INTO bl_cl.log_etl (procedure_name, rows_affected, log_message)
VALUES (p_procedure_name, p_rows_affected, p_log_message);
EXCEPTION
WHEN OTHERS THEN
RAISE EXCEPTION 'Error inserting log: %', SQLERRM;
END;

CREATE OR REPLACE FUNCTION bl_cl.func_get_clients_dm_data()
RETURNS SETOF bl_cl.dim_clients_type
LANGUAGE plpgsql
AS $function$
DECLARE
  cur REFCursor;
  rec bl_cl.dim_clients_type;
BEGIN
  OPEN cur FOR
  SELECT
      c.client_src_id,
      c.client,
      c.source_system,
      c.source_entity
  FROM bl_3nf.ce_clients c;
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      RETURN NEXT rec;
  END LOOP;
  CLOSE cur;
END;
$function$
;

CREATE OR REPLACE FUNCTION bl_cl.func_get_dates_dm_data()
RETURNS TABLE(date_id integer, full_date date, day_of_week_number integer, day_of_week_desc character varying, weekend_flag integer, day_of_month_number integer, month_value character varying, month_desc character varying, year_value character varying)
LANGUAGE plpgsql
AS $function$
BEGIN
RETURN QUERY
WITH dates AS (
SELECT
generate_series('2010-01-01'::DATE, '2030-12-31'::DATE, '1 day'::INTERVAL)::DATE AS full_date
)
SELECT
(EXTRACT(YEAR FROM d.full_date) * 10000 + EXTRACT(MONTH FROM d.full_date) * 100 + EXTRACT(DAY FROM d.full_date))::INT AS date_id,
d.full_date,
EXTRACT(DOW FROM d.full_date)::INT AS day_of_week_number,
TO_CHAR(d.full_date, 'Day')::VARCHAR(25) AS day_of_week_desc,
CASE WHEN EXTRACT(DOW FROM d.full_date) IN (0, 6) THEN 1 ELSE 0 END AS weekend_flag,
EXTRACT(DAY FROM d.full_date)::INT AS day_of_month_number,
LPAD(EXTRACT(MONTH FROM d.full_date)::TEXT, 2, '0')::VARCHAR(2) AS month_value,
TO_CHAR(d.full_date, 'Month')::VARCHAR(25) AS month_desc,
EXTRACT(YEAR FROM d.full_date)::TEXT::VARCHAR(4) AS year_value
FROM dates d;
END;
$function$
;

CREATE OR REPLACE FUNCTION bl_cl.func_get_employees_scd_dm_data()
RETURNS TABLE(employee_src_id character varying, employee character varying, start_dt date, end_dt date, is_active character varying, insert_dt date, source_system character varying, source_entity character varying)
LANGUAGE plpgsql
AS $function$
DECLARE
cur CURSOR FOR
SELECT
e.employee_src_id,
e.employee,
e.start_dt,
e.end_dt,
e.is_active,
e.insert_dt,
e.source_system,
e.source_entity
FROM bl_3nf.ce_employees_scd e;
rec RECORD;
BEGIN
OPEN cur;
LOOP
FETCH cur INTO rec;
EXIT WHEN NOT FOUND;
employee_src_id := rec.employee_src_id;
employee := rec.employee;
start_dt := rec.start_dt;
end_dt := rec.end_dt;
is_active := rec.is_active;
insert_dt := rec.insert_dt;
source_system := rec.source_system;
source_entity := rec.source_entity;
RETURN NEXT;
END LOOP;
CLOSE cur;
END;
$function$
;

CREATE OR REPLACE FUNCTION bl_cl.func_get_payment_forms_dm_data()
RETURNS SETOF bl_cl.dim_payment_forms_type
LANGUAGE plpgsql
AS $function$
DECLARE
  cur REFCursor;
  rec bl_cl.dim_payment_forms_type;
BEGIN
  OPEN cur FOR
  SELECT
      p.payment_src_id AS payment_form_src_id,
      p.form_of_payment,
      p.source_system,
      p.source_entity
  FROM bl_3nf.ce_payments p;
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      RETURN NEXT rec;
  END LOOP;
  CLOSE cur;
END;
$function$
;

CREATE OR REPLACE FUNCTION bl_cl.func_get_products_dm_data()
RETURNS SETOF bl_cl.dim_products_type
LANGUAGE plpgsql
AS $function$
DECLARE
  cur REFCursor;
  rec bl_cl.dim_products_type;
BEGIN
  OPEN cur FOR
  SELECT
      p.product_src_id,
      p.product,
      s.subcategory,
      c.category,
      p.source_system,
      p.source_entity
  FROM bl_3nf.ce_products p
  JOIN bl_3nf.ce_product_subcategories s ON p.subcategory_id = s.subcategory_id
  JOIN bl_3nf.ce_product_categories c ON s.category_id = c.category_id;
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      RETURN NEXT rec;
  END LOOP;
  CLOSE cur;
END;
$function$
;

CREATE OR REPLACE FUNCTION bl_cl.func_get_stations_dm_data()
RETURNS SETOF bl_cl.dim_stations_type
LANGUAGE plpgsql
AS $function$
DECLARE
  cur REFCursor;
  rec bl_cl.dim_stations_type;
BEGIN
  OPEN cur FOR
  SELECT
      s.station_src_id,
      s.city,
      s.capital,
      s.state,
      s.source_system,
      s.source_entity
  FROM bl_3nf.ce_stations s;
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      RETURN NEXT rec;
  END LOOP;
  CLOSE cur;
END;
$function$
;

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_dim_clients()
LANGUAGE plpgsql
AS $procedure$
DECLARE
  rows_affected INT := 0;
  temp_rows INT;
  rec bl_cl.dim_clients_type;
  cur REFCursor;
  dynamic_query TEXT;
BEGIN
  OPEN cur FOR SELECT * FROM bl_cl.func_get_clients_dm_data();
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      dynamic_query := 'INSERT INTO bl_dm.dim_clients (client_surr_id, client_src_id, client, insert_dt, update_dt, source_system, source_entity)
                        VALUES (nextval(''bl_dm.seq_dim_clients''), $1, $2, CURRENT_DATE, CURRENT_DATE, $3, $4)
                        ON CONFLICT (client_src_id, source_system, source_entity)
                        DO UPDATE SET
                            client = EXCLUDED.client,
                            update_dt = CURRENT_DATE
                        WHERE bl_dm.dim_clients.client <> EXCLUDED.client';
      EXECUTE dynamic_query USING rec.client_src_id, rec.client, rec.source_system, rec.source_entity;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CLOSE cur;
  CALL bl_cl.proc_insert_log('proc_load_dim_clients', rows_affected, 'Success: DIM_CLIENTS loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_dim_clients', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$procedure$
;

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_dim_dates()
LANGUAGE plpgsql
AS $procedure$
DECLARE
rows_affected INT := 0;
temp_rows INT;
rec RECORD;
cur REFCursor;
BEGIN
OPEN cur FOR SELECT * FROM bl_cl.func_get_dates_dm_data();
LOOP
    FETCH cur INTO rec;
    EXIT WHEN NOT FOUND;
    INSERT INTO bl_dm.dim_dates (date_id, full_date, day_of_week_number, day_of_week_desc, weekend_flag, day_of_month_number, month_value, month_desc, year_value)
    VALUES (rec.date_id, rec.full_date, rec.day_of_week_number, rec.day_of_week_desc, rec.weekend_flag, rec.day_of_month_number, rec.month_value, rec.month_desc, rec.year_value)
    ON CONFLICT (date_id) DO NOTHING;
    GET DIAGNOSTICS temp_rows = ROW_COUNT;
    rows_affected := rows_affected + temp_rows;
END LOOP;
CLOSE cur;
CALL bl_cl.proc_insert_log('proc_load_dim_dates', rows_affected, 'Success: DIM_DATES loaded');
EXCEPTION
WHEN OTHERS THEN
    CALL bl_cl.proc_insert_log('proc_load_dim_dates', 0, 'Error: ' || SQLERRM);
    RAISE;
END;
$procedure$
;

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_dim_employees_scd()
LANGUAGE plpgsql
AS $procedure$
DECLARE
rows_affected INT := 0;
temp_rows INT;
rec RECORD;
cur CURSOR FOR SELECT * FROM bl_cl.func_get_employees_scd_dm_data();
dynamic_query TEXT;
BEGIN
OPEN cur;
LOOP
    FETCH cur INTO rec;
    EXIT WHEN NOT FOUND;
    IF rec.employee_src_id = 'n.a.' THEN
        CONTINUE;
    END IF;
    dynamic_query := 'INSERT INTO bl_dm.dim_employees_scd (employee_surr_id, employee_src_id, employee, start_dt, end_dt, is_active, insert_dt, source_system, source_entity)
                      VALUES (nextval(''bl_dm.seq_dim_employees_scd''), $1, $2, $3, $4, $5, $6, $7, $8)
                      ON CONFLICT (employee_src_id, start_dt)
                      DO UPDATE SET
                          employee = EXCLUDED.employee,
                          end_dt = EXCLUDED.end_dt,
                          is_active = EXCLUDED.is_active,
                          insert_dt = EXCLUDED.insert_dt,
                          source_system = EXCLUDED.source_system,
                          source_entity = EXCLUDED.source_entity
                      WHERE bl_dm.dim_employees_scd.employee <> EXCLUDED.employee OR
                            bl_dm.dim_employees_scd.end_dt <> EXCLUDED.end_dt OR
                            bl_dm.dim_employees_scd.is_active <> EXCLUDED.is_active';
    EXECUTE dynamic_query USING rec.employee_src_id, rec.employee, rec.start_dt, rec.end_dt, rec.is_active, rec.insert_dt, rec.source_system, rec.source_entity;
    GET DIAGNOSTICS temp_rows = ROW_COUNT;
    rows_affected := rows_affected + temp_rows;
END LOOP;
CLOSE cur;
CALL bl_cl.proc_insert_log('proc_load_dim_employees_scd', rows_affected, 'Success: DIM_EMPLOYEES_SCD loaded');
EXCEPTION
WHEN OTHERS THEN
    CALL bl_cl.proc_insert_log('proc_load_dim_employees_scd', 0, 'Error: ' || SQLERRM);
    RAISE;
END;
$procedure$
;

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_dim_payment_forms()
LANGUAGE plpgsql
AS $procedure$
DECLARE
  rows_affected INT := 0;
  temp_rows INT;
  rec bl_cl.dim_payment_forms_type;
  cur REFCursor;
  dynamic_query TEXT;
BEGIN
  OPEN cur FOR SELECT * FROM bl_cl.func_get_payment_forms_dm_data();
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      dynamic_query := 'INSERT INTO bl_dm.dim_payment_forms (payment_form_surr_id, payment_form_src_id, form_of_payment, insert_dt, update_dt, source_system, source_entity)
                        VALUES (nextval(''bl_dm.seq_dim_payment_forms''), $1, $2, CURRENT_DATE, CURRENT_DATE, $3, $4)
                        ON CONFLICT (payment_form_src_id, source_system, source_entity)
                        DO UPDATE SET
                            form_of_payment = EXCLUDED.form_of_payment,
                            update_dt = CURRENT_DATE
                        WHERE bl_dm.dim_payment_forms.form_of_payment <> EXCLUDED.form_of_payment';
      EXECUTE dynamic_query USING rec.payment_form_src_id, rec.form_of_payment, rec.source_system, rec.source_entity;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CLOSE cur;
  CALL bl_cl.proc_insert_log('proc_load_dim_payment_forms', rows_affected, 'Success: DIM_PAYMENT_FORMS loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_dim_payment_forms', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$procedure$
;

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_dim_products()
LANGUAGE plpgsql
AS $procedure$
DECLARE
  rows_affected INT := 0;
  temp_rows INT;
  rec bl_cl.dim_products_type;
  cur REFCursor;
  dynamic_query TEXT;
BEGIN
  OPEN cur FOR SELECT * FROM bl_cl.func_get_products_dm_data();
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      dynamic_query := 'INSERT INTO bl_dm.dim_productss (product_surr_id, product_src_id, product, subcategory, category, insert_dt, update_dt, source_system, source_entity)
                        VALUES (nextval(''bl_dm.seq_dim_productss''), $1, $2, $3, $4, CURRENT_DATE, CURRENT_DATE, $5, $6)
                        ON CONFLICT (product_src_id, source_system, source_entity)
                        DO UPDATE SET
                            product = EXCLUDED.product,
                            subcategory = EXCLUDED.subcategory,
                            category = EXCLUDED.category,
                            update_dt = CURRENT_DATE
                        WHERE bl_dm.dim_productss.product <> EXCLUDED.product OR
                              bl_dm.dim_productss.subcategory <> EXCLUDED.subcategory OR
                              bl_dm.dim_productss.category <> EXCLUDED.category';
      EXECUTE dynamic_query USING rec.product_src_id, rec.product, rec.subcategory, rec.category, rec.source_system, rec.source_entity;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CLOSE cur;
  CALL bl_cl.proc_insert_log('proc_load_dim_products', rows_affected, 'Success: DIM_PRODUCTS loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_dim_products', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$procedure$
;

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_dim_stations()
LANGUAGE plpgsql
AS $procedure$
DECLARE
  rows_affected INT := 0;
  temp_rows INT;
  rec bl_cl.dim_stations_type;
  cur REFCursor;
  dynamic_query TEXT;
BEGIN
  OPEN cur FOR SELECT * FROM bl_cl.func_get_stations_dm_data();
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      dynamic_query := 'INSERT INTO bl_dm.dim_stations (station_surr_id, station_src_id, city, capital, state, insert_dt, update_dt, source_system, source_entity)
                        VALUES (nextval(''bl_dm.seq_dim_stations''), $1, $2, $3, $4, CURRENT_DATE, CURRENT_DATE, $5, $6)
                        ON CONFLICT (station_src_id, source_system, source_entity)
                        DO UPDATE SET
                            city = EXCLUDED.city,
                            capital = EXCLUDED.capital,
                            state = EXCLUDED.state,
                            update_dt = CURRENT_DATE
                        WHERE bl_dm.dim_stations.city <> EXCLUDED.city OR
                              bl_dm.dim_stations.capital <> EXCLUDED.capital OR
                              bl_dm.dim_stations.state <> EXCLUDED.state';
      EXECUTE dynamic_query USING rec.station_src_id, rec.city, rec.capital, rec.state, rec.source_system, rec.source_entity;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CLOSE cur;
  CALL bl_cl.proc_insert_log('proc_load_dim_stations', rows_affected, 'Success: DIM_STATIONS loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_dim_stations', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$procedure$
;

GRANT USAGE ON SCHEMA bl_cl TO public;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA bl_cl TO public;
GRANT EXECUTE ON ALL PROCEDURES IN SCHEMA bl_cl TO public;
GRANT SELECT, INSERT ON bl_cl.log_etl TO public;