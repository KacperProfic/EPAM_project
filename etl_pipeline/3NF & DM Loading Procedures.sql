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
CREATE OR REPLACE FUNCTION bl_cl.func_get_stations_data()
RETURNS TABLE (
  station_src_id VARCHAR(100),
  capital VARCHAR(5),
  state VARCHAR(100),
  city VARCHAR(100),
  insert_dt DATE,
  update_dt DATE,
  source_system VARCHAR(100),
  source_entity VARCHAR(100)
)
LANGUAGE plpgsql
AS $$  
BEGIN
  RETURN QUERY
  SELECT DISTINCT CAST((s1.station_code || s1.state) AS VARCHAR(100)) AS station_src_id,
         CAST(COALESCE(s1.capital, 'N') AS VARCHAR(5)) AS capital,
         CAST(COALESCE(s1.state, 'n.a.') AS VARCHAR(100)) AS state,
         CAST(COALESCE(s1.city, 'n.a.') AS VARCHAR(100)) AS city,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_self_service_sales.src_self_service_sales AS s1
  WHERE s1.station_code IS NOT NULL AND s1.state IS NOT NULL
  UNION
  SELECT DISTINCT CAST((s2.station_code || s2.state) AS VARCHAR(100)) AS station_src_id,
         CAST(COALESCE(s2.capital, 'N') AS VARCHAR(5)) AS capital,
         CAST(COALESCE(s2.state, 'n.a.') AS VARCHAR(100)) AS state,
         CAST(COALESCE(s2.city, 'n.a.') AS VARCHAR(100)) AS city,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_STANDARD_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_STANDARD_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_standard_sales.src_standard_sales AS s2
  WHERE s2.station_code IS NOT NULL AND s2.state IS NOT NULL;
END;
$$;
CREATE OR REPLACE PROCEDURE bl_cl.proc_load_ce_stations()
LANGUAGE plpgsql
AS $$  
DECLARE
  rec RECORD;
  rows_affected INT := 0;
  temp_rows INT;
BEGIN
  INSERT INTO bl_3nf.ce_stations (station_id, station_src_id, capital, state, city, insert_dt, update_dt, source_system, source_entity)
  VALUES (-1, 'n.a.', 'N', 'n.a.', 'n.a.', CURRENT_DATE, CURRENT_DATE, 'MANUAL', 'MANUAL')
  ON CONFLICT (station_src_id, source_system, source_entity) DO NOTHING;
  GET DIAGNOSTICS temp_rows = ROW_COUNT;
  rows_affected := rows_affected + temp_rows;
  FOR rec IN SELECT * FROM bl_cl.func_get_stations_data() LOOP
      INSERT INTO bl_3nf.ce_stations (station_src_id, capital, state, city, insert_dt, update_dt, source_system, source_entity)
      VALUES (rec.station_src_id, rec.capital, rec.state, rec.city, rec.insert_dt, rec.update_dt, rec.source_system, rec.source_entity)
      ON CONFLICT (station_src_id, source_system, source_entity)
      DO UPDATE SET
          capital = EXCLUDED.capital,
          state = EXCLUDED.state,
          city = EXCLUDED.city,
          update_dt = CURRENT_DATE
      WHERE bl_3nf.ce_stations.capital <> EXCLUDED.capital OR
            bl_3nf.ce_stations.state <> EXCLUDED.state OR
            bl_3nf.ce_stations.city <> EXCLUDED.city;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CALL bl_cl.proc_insert_log('proc_load_ce_stations', rows_affected, 'Success: Stations loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_ce_stations', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$$;
CREATE OR REPLACE FUNCTION bl_cl.func_get_clients_data()
RETURNS TABLE (
  client_src_id VARCHAR(100),
  client VARCHAR(100),
  client_doc_id VARCHAR(100),
  insert_dt DATE,
  update_dt DATE,
  source_system VARCHAR(100),
  source_entity VARCHAR(100)
)
LANGUAGE plpgsql
AS $$  
BEGIN
  RETURN QUERY
  SELECT DISTINCT CAST(COALESCE(s1.client_doc_id, 'n.a.') AS VARCHAR(100)) AS client_src_id,
         CAST(COALESCE(s1.client, 'n.a.') AS VARCHAR(100)) AS client,
         CAST(COALESCE(s1.client_doc_id, 'n.a.') AS VARCHAR(100)) AS client_doc_id,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_self_service_sales.src_self_service_sales AS s1
  WHERE s1.client_doc_id IS NOT NULL
  UNION
  SELECT DISTINCT CAST(COALESCE(s2.client_doc_id, 'n.a.') AS VARCHAR(100)) AS client_src_id,
         CAST(COALESCE(s2.client, 'n.a.') AS VARCHAR(100)) AS client,
         CAST(COALESCE(s2.client_doc_id, 'n.a.') AS VARCHAR(100)) AS client_doc_id,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_STANDARD_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_STANDARD_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_standard_sales.src_standard_sales AS s2
  WHERE s2.client_doc_id IS NOT NULL;
END;
$$;
CREATE OR REPLACE PROCEDURE bl_cl.proc_load_ce_clients()
LANGUAGE plpgsql
AS $$  
DECLARE
  rec RECORD;
  rows_affected INT := 0;
  temp_rows INT;
BEGIN
  INSERT INTO bl_3nf.ce_clients (client_id, client_src_id, client, client_doc_id, insert_dt, update_dt, source_system, source_entity)
  VALUES (-1, 'n.a.', 'n.a.', 'n.a.', CURRENT_DATE, CURRENT_DATE, 'MANUAL', 'MANUAL')
  ON CONFLICT (client_src_id, source_system, source_entity) DO NOTHING;
  GET DIAGNOSTICS temp_rows = ROW_COUNT;
  rows_affected := rows_affected + temp_rows;
  FOR rec IN SELECT * FROM bl_cl.func_get_clients_data() LOOP
      INSERT INTO bl_3nf.ce_clients (client_src_id, client, client_doc_id, insert_dt, update_dt, source_system, source_entity)
      VALUES (rec.client_src_id, rec.client, rec.client_doc_id, rec.insert_dt, rec.update_dt, rec.source_system, rec.source_entity)
      ON CONFLICT (client_src_id, source_system, source_entity)
      DO UPDATE SET
          client = EXCLUDED.client,
          client_doc_id = EXCLUDED.client_doc_id,
          update_dt = CURRENT_DATE
      WHERE bl_3nf.ce_clients.client <> EXCLUDED.client OR
            bl_3nf.ce_clients.client_doc_id <> EXCLUDED.client_doc_id;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CALL bl_cl.proc_insert_log('proc_load_ce_clients', rows_affected, 'Success: Clients loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_ce_clients', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$$;
CREATE OR REPLACE FUNCTION bl_cl.func_get_employees_data()
RETURNS TABLE (
  employee_src_id VARCHAR(100),
  employee VARCHAR(100),
  employee_doc_id VARCHAR(100),
  source_system VARCHAR(100),
  source_entity VARCHAR(100)
)
LANGUAGE plpgsql
AS $$  
BEGIN
  RETURN QUERY
  SELECT DISTINCT ON (s1.employee_doc_id)
         CAST(COALESCE(s1.employee_doc_id, 'n.a.') AS VARCHAR(100)) AS employee_src_id,
         CAST(COALESCE(s1.employee, 'n.a.') AS VARCHAR(100)) AS employee,
         CAST(COALESCE(s1.employee_doc_id, 'n.a.') AS VARCHAR(100)) AS employee_doc_id,
         CAST('SA_STANDARD_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_STANDARD_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_standard_sales.src_standard_sales AS s1
  WHERE s1.employee_doc_id IS NOT NULL
  ORDER BY s1.employee_doc_id, s1.sale_date_time DESC;
END;
$$;
CREATE OR REPLACE PROCEDURE bl_cl.proc_load_ce_employees_scd()
LANGUAGE plpgsql
AS $$  
DECLARE
  rec RECORD;
  rows_affected INT := 0;
  temp_rows INT;
  existing_employee VARCHAR(100);
  existing_id BIGINT;
BEGIN
  INSERT INTO bl_3nf.ce_employees_scd (employee_id, employee_src_id, employee, employee_doc_id, start_dt, end_dt, is_active, insert_dt, update_dt, source_system, source_entity)
  VALUES (-1, 'n.a.', 'n.a.', 'n.a.', '1990-01-01'::DATE, '9999-12-31'::DATE, 'Y', CURRENT_DATE, CURRENT_DATE, 'MANUAL', 'MANUAL')
  ON CONFLICT (employee_src_id, start_dt) DO NOTHING;
  GET DIAGNOSTICS temp_rows = ROW_COUNT;
  rows_affected := rows_affected + temp_rows;
  FOR rec IN SELECT * FROM bl_cl.func_get_employees_data() LOOP
      SELECT employee_id, COALESCE(employee, 'n.a.') INTO existing_id, existing_employee
      FROM bl_3nf.ce_employees_scd
      WHERE employee_src_id = rec.employee_src_id
        AND source_system = rec.source_system
        AND source_entity = rec.source_entity
        AND is_active = 'Y';
      IF FOUND THEN
          IF COALESCE(existing_employee, 'n.a.') <> COALESCE(rec.employee, 'n.a.') THEN
              UPDATE bl_3nf.ce_employees_scd
              SET end_dt = CURRENT_DATE - INTERVAL '1 day',
                  is_active = 'N',
                  update_dt = CURRENT_DATE
              WHERE employee_id = existing_id;
              GET DIAGNOSTICS temp_rows = ROW_COUNT;
              rows_affected := rows_affected + temp_rows;
              INSERT INTO bl_3nf.ce_employees_scd (employee_src_id, employee, employee_doc_id, start_dt, end_dt, is_active, insert_dt, update_dt, source_system, source_entity)
              VALUES (rec.employee_src_id, rec.employee, rec.employee_doc_id, CURRENT_DATE, '9999-12-31'::DATE, 'Y', CURRENT_DATE, CURRENT_DATE, rec.source_system, rec.source_entity)
              ON CONFLICT (employee_src_id, start_dt) DO NOTHING;
              GET DIAGNOSTICS temp_rows = ROW_COUNT;
              rows_affected := rows_affected + temp_rows;
          END IF;
      ELSE
          INSERT INTO bl_3nf.ce_employees_scd (employee_src_id, employee, employee_doc_id, start_dt, end_dt, is_active, insert_dt, update_dt, source_system, source_entity)
          VALUES (rec.employee_src_id, rec.employee, rec.employee_doc_id, '1990-01-01'::DATE, '9999-12-31'::DATE, 'Y', CURRENT_DATE, CURRENT_DATE, rec.source_system, rec.source_entity)
          ON CONFLICT (employee_src_id, start_dt) DO NOTHING;
          GET DIAGNOSTICS temp_rows = ROW_COUNT;
          rows_affected := rows_affected + temp_rows;
      END IF;
  END LOOP;
  CALL bl_cl.proc_insert_log('proc_load_ce_employees_scd', rows_affected, 'Success: Employees SCD loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_ce_employees_scd', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$$;
CREATE OR REPLACE FUNCTION bl_cl.func_get_payments_data()
RETURNS TABLE (
  payment_src_id VARCHAR(100),
  form_of_payment VARCHAR(100),
  insert_dt DATE,
  update_dt DATE,
  source_system VARCHAR(100),
  source_entity VARCHAR(100)
)
LANGUAGE plpgsql
AS $$  
BEGIN
  RETURN QUERY
  SELECT DISTINCT CAST(COALESCE(s1.form_of_payment, 'n.a.') AS VARCHAR(100)) AS payment_src_id,
         CAST(COALESCE(s1.form_of_payment, 'n.a.') AS VARCHAR(100)) AS form_of_payment,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_self_service_sales.src_self_service_sales AS s1
  WHERE s1.form_of_payment IS NOT NULL
  UNION
  SELECT DISTINCT CAST(COALESCE(s2.form_of_payment, 'n.a.') AS VARCHAR(100)) AS payment_src_id,
         CAST(COALESCE(s2.form_of_payment, 'n.a.') AS VARCHAR(100)) AS form_of_payment,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_STANDARD_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_STANDARD_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_standard_sales.src_standard_sales AS s2
  WHERE s2.form_of_payment IS NOT NULL;
END;
$$;
CREATE OR REPLACE PROCEDURE bl_cl.proc_load_ce_payments()
LANGUAGE plpgsql
AS $$  
DECLARE
  rec RECORD;
  rows_affected INT := 0;
  temp_rows INT;
BEGIN
  INSERT INTO bl_3nf.ce_payments (payment_id, payment_src_id, form_of_payment, insert_dt, update_dt, source_system, source_entity)
  VALUES (-1, 'n.a.', 'n.a.', CURRENT_DATE, CURRENT_DATE, 'MANUAL', 'MANUAL')
  ON CONFLICT (payment_src_id, source_system, source_entity) DO NOTHING;
  GET DIAGNOSTICS temp_rows = ROW_COUNT;
  rows_affected := rows_affected + temp_rows;
  FOR rec IN SELECT * FROM bl_cl.func_get_payments_data() LOOP
      INSERT INTO bl_3nf.ce_payments (payment_src_id, form_of_payment, insert_dt, update_dt, source_system, source_entity)
      VALUES (rec.payment_src_id, rec.form_of_payment, rec.insert_dt, rec.update_dt, rec.source_system, rec.source_entity)
      ON CONFLICT (payment_src_id, source_system, source_entity)
      DO UPDATE SET
          form_of_payment = EXCLUDED.form_of_payment,
          update_dt = CURRENT_DATE
      WHERE bl_3nf.ce_payments.form_of_payment <> EXCLUDED.form_of_payment;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CALL bl_cl.proc_insert_log('proc_load_ce_payments', rows_affected, 'Success: Payment forms loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_ce_payments', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$$;
CREATE OR REPLACE FUNCTION bl_cl.func_get_product_categories_data()
RETURNS TABLE (
  category_src_id VARCHAR(100),
  category VARCHAR(100),
  insert_dt DATE,
  update_dt DATE,
  source_system VARCHAR(100),
  source_entity VARCHAR(100)
)
LANGUAGE plpgsql
AS $$  
BEGIN
  RETURN QUERY
  SELECT DISTINCT CAST(COALESCE(s1.category, 'n.a.') AS VARCHAR(100)) AS category_src_id,
         CAST(COALESCE(s1.category, 'n.a.') AS VARCHAR(100)) AS category,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_self_service_sales.src_self_service_sales AS s1
  WHERE s1.category IS NOT NULL
  UNION
  SELECT DISTINCT CAST(COALESCE(s2.category, 'n.a.') AS VARCHAR(100)) AS category_src_id,
         CAST(COALESCE(s2.category, 'n.a.') AS VARCHAR(100)) AS category,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_STANDARD_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_STANDARD_SALES' AS VARCHAR(100)) AS source_entity
  FROM sa_standard_sales.src_standard_sales AS s2
  WHERE s2.category IS NOT NULL;
END;
$$;
CREATE OR REPLACE PROCEDURE bl_cl.proc_load_ce_product_categories()
LANGUAGE plpgsql
AS $$  
DECLARE
  rec RECORD;
  rows_affected INT := 0;
  temp_rows INT;
BEGIN
  INSERT INTO bl_3nf.ce_product_categories (category_id, category_src_id, category, insert_dt, update_dt, source_system, source_entity)
  VALUES (-1, 'n.a.', 'n.a.', CURRENT_DATE, CURRENT_DATE, 'MANUAL', 'MANUAL')
  ON CONFLICT (category_src_id, source_system, source_entity) DO NOTHING;
  GET DIAGNOSTICS temp_rows = ROW_COUNT;
  rows_affected := rows_affected + temp_rows;
  FOR rec IN SELECT * FROM bl_cl.func_get_product_categories_data() LOOP
      INSERT INTO bl_3nf.ce_product_categories (category_src_id, category, insert_dt, update_dt, source_system, source_entity)
      VALUES (rec.category_src_id, rec.category, rec.insert_dt, rec.update_dt, rec.source_system, rec.source_entity)
      ON CONFLICT (category_src_id, source_system, source_entity)
      DO UPDATE SET
          category = EXCLUDED.category,
          update_dt = CURRENT_DATE
      WHERE bl_3nf.ce_product_categories.category <> EXCLUDED.category;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CALL bl_cl.proc_insert_log('proc_load_ce_product_categories', rows_affected, 'Success: Product categories loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_ce_product_categories', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$$;
CREATE OR REPLACE FUNCTION bl_cl.func_get_product_subcategories_data()
RETURNS TABLE (
  subcategory_src_id VARCHAR(100),
  subcategory VARCHAR(100),
  category_id BIGINT,
  insert_dt DATE,
  update_dt DATE,
  source_system VARCHAR(100),
  source_entity VARCHAR(100)
)
LANGUAGE plpgsql
AS $$  
BEGIN
  RETURN QUERY
  SELECT DISTINCT CAST(COALESCE(src.subcategory, 'n.a.') AS VARCHAR(100)) AS subcategory_src_id,
         CAST(COALESCE(src.subcategory, 'n.a.') AS VARCHAR(100)) AS subcategory,
         COALESCE(tgt.category_id, -1) AS category_id,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_entity
  FROM (SELECT DISTINCT s1.subcategory, s1.category FROM sa_self_service_sales.src_self_service_sales AS s1 WHERE s1.subcategory IS NOT NULL) AS src
  LEFT JOIN bl_3nf.ce_product_categories tgt ON src.category = tgt.category_src_id
      AND tgt.source_system = 'SA_SELF_SERVICE_SALES' AND tgt.source_entity = 'SRC_SELF_SERVICE_SALES'
  UNION
  SELECT DISTINCT CAST(COALESCE(src.subcategory, 'n.a.') AS VARCHAR(100)) AS subcategory_src_id,
         CAST(COALESCE(src.subcategory, 'n.a.') AS VARCHAR(100)) AS subcategory,
         COALESCE(tgt.category_id, -1) AS category_id,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_STANDARD_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_STANDARD_SALES' AS VARCHAR(100)) AS source_entity
  FROM (SELECT DISTINCT s2.subcategory, s2.category FROM sa_standard_sales.src_standard_sales AS s2 WHERE s2.subcategory IS NOT NULL) AS src
  LEFT JOIN bl_3nf.ce_product_categories tgt ON src.category = tgt.category_src_id
      AND tgt.source_system = 'SA_STANDARD_SALES' AND tgt.source_entity = 'SRC_STANDARD_SALES';
END;
$$;
CREATE OR REPLACE PROCEDURE bl_cl.proc_load_ce_product_subcategories()
LANGUAGE plpgsql
AS $$  
DECLARE
  rec RECORD;
  rows_affected INT := 0;
  temp_rows INT;
BEGIN
  INSERT INTO bl_3nf.ce_product_subcategories (subcategory_id, subcategory_src_id, subcategory, category_id, insert_dt, update_dt, source_system, source_entity)
  VALUES (-1, 'n.a.', 'n.a.', -1, CURRENT_DATE, CURRENT_DATE, 'MANUAL', 'MANUAL')
  ON CONFLICT (subcategory_src_id, source_system, source_entity) DO NOTHING;
  GET DIAGNOSTICS temp_rows = ROW_COUNT;
  rows_affected := rows_affected + temp_rows;
  FOR rec IN SELECT * FROM bl_cl.func_get_product_subcategories_data() LOOP
      INSERT INTO bl_3nf.ce_product_subcategories (subcategory_src_id, subcategory, category_id, insert_dt, update_dt, source_system, source_entity)
      VALUES (rec.subcategory_src_id, rec.subcategory, rec.category_id, rec.insert_dt, rec.update_dt, rec.source_system, rec.source_entity)
      ON CONFLICT (subcategory_src_id, source_system, source_entity)
      DO UPDATE SET
          subcategory = EXCLUDED.subcategory,
          category_id = EXCLUDED.category_id,
          update_dt = CURRENT_DATE
      WHERE bl_3nf.ce_product_subcategories.subcategory <> EXCLUDED.subcategory OR
            bl_3nf.ce_product_subcategories.category_id <> EXCLUDED.category_id;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CALL bl_cl.proc_insert_log('proc_load_ce_product_subcategories', rows_affected, 'Success: Product subcategories loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_ce_product_subcategories', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$$;
CREATE OR REPLACE FUNCTION bl_cl.func_get_products_data()
RETURNS TABLE (
  product_src_id VARCHAR(200),
  product VARCHAR(200),
  subcategory_id BIGINT,
  insert_dt DATE,
  update_dt DATE,
  source_system VARCHAR(100),
  source_entity VARCHAR(100)
)
LANGUAGE plpgsql
AS $$  
BEGIN
  RETURN QUERY
  SELECT DISTINCT CAST(COALESCE(src.product, 'n.a.') AS VARCHAR(200)) AS product_src_id,
         CAST(COALESCE(src.product, 'n.a.') AS VARCHAR(200)) AS product,
         COALESCE(tgt.subcategory_id, -1) AS subcategory_id,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_SELF_SERVICE_SALES' AS VARCHAR(100)) AS source_entity
  FROM (SELECT DISTINCT s1.product, s1.subcategory FROM sa_self_service_sales.src_self_service_sales AS s1 WHERE s1.product IS NOT NULL) AS src
  LEFT JOIN bl_3nf.ce_product_subcategories tgt ON src.subcategory = tgt.subcategory_src_id
      AND tgt.source_system = 'SA_SELF_SERVICE_SALES' AND tgt.source_entity = 'SRC_SELF_SERVICE_SALES'
  UNION
  SELECT DISTINCT CAST(COALESCE(src.product, 'n.a.') AS VARCHAR(200)) AS product_src_id,
         CAST(COALESCE(src.product, 'n.a.') AS VARCHAR(200)) AS product,
         COALESCE(tgt.subcategory_id, -1) AS subcategory_id,
         CURRENT_DATE AS insert_dt,
         CURRENT_DATE AS update_dt,
         CAST('SA_STANDARD_SALES' AS VARCHAR(100)) AS source_system,
         CAST('SRC_STANDARD_SALES' AS VARCHAR(100)) AS source_entity
  FROM (SELECT DISTINCT s2.product, s2.subcategory FROM sa_standard_sales.src_standard_sales AS s2 WHERE s2.product IS NOT NULL) AS src
  LEFT JOIN bl_3nf.ce_product_subcategories tgt ON src.subcategory = tgt.subcategory_src_id
      AND tgt.source_system = 'SA_STANDARD_SALES' AND tgt.source_entity = 'SRC_STANDARD_SALES';
END;
$$;
CREATE OR REPLACE PROCEDURE bl_cl.proc_load_ce_products()
LANGUAGE plpgsql
AS $$  
DECLARE
  rec RECORD;
  rows_affected INT := 0;
  temp_rows INT;
BEGIN
  INSERT INTO bl_3nf.ce_products (product_id, product_src_id, product, subcategory_id, insert_dt, update_dt, source_system, source_entity)
  VALUES (-1, 'n.a.', 'n.a.', -1, CURRENT_DATE, CURRENT_DATE, 'MANUAL', 'MANUAL')
  ON CONFLICT (product_src_id, source_system, source_entity) DO NOTHING;
  GET DIAGNOSTICS temp_rows = ROW_COUNT;
  rows_affected := rows_affected + temp_rows;
  FOR rec IN SELECT * FROM bl_cl.func_get_products_data() LOOP
      INSERT INTO bl_3nf.ce_products (product_src_id, product, subcategory_id, insert_dt, update_dt, source_system, source_entity)
      VALUES (rec.product_src_id, rec.product, rec.subcategory_id, rec.insert_dt, rec.update_dt, rec.source_system, rec.source_entity)
      ON CONFLICT (product_src_id, source_system, source_entity)
      DO UPDATE SET
          product = EXCLUDED.product,
          subcategory_id = EXCLUDED.subcategory_id,
          update_dt = CURRENT_DATE
      WHERE bl_3nf.ce_products.product <> EXCLUDED.product OR
            bl_3nf.ce_products.subcategory_id <> EXCLUDED.subcategory_id;
      GET DIAGNOSTICS temp_rows = ROW_COUNT;
      rows_affected := rows_affected + temp_rows;
  END LOOP;
  CALL bl_cl.proc_insert_log('proc_load_ce_products', rows_affected, 'Success: Products loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_ce_products', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$$;
GRANT USAGE ON SCHEMA bl_cl TO public;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA bl_cl TO public;
GRANT EXECUTE ON ALL PROCEDURES IN SCHEMA bl_cl TO public;
GRANT SELECT, INSERT ON bl_cl.log_etl TO public; CREATE SCHEMA IF NOT EXISTS bl_cl;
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
DROP FUNCTION IF EXISTS bl_cl.func_get_employees_scd_dm_data();

CREATE OR REPLACE FUNCTION bl_cl.func_get_employees_scd_dm_data()
RETURNS SETOF bl_cl.dim_employees_scd_type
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
  FROM bl_3nf.ce_employees_scd e
  WHERE e.is_active = 'Y';  
  rec bl_cl.dim_employees_scd_type;
BEGIN
  OPEN cur;
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;
      RETURN NEXT rec;
  END LOOP;
  CLOSE cur;
END;
$function$;

DROP TYPE IF EXISTS bl_cl.dim_employees_scd_type CASCADE;

CREATE TYPE bl_cl.dim_employees_scd_type AS (
  employee_src_id VARCHAR(100),
  employee VARCHAR(100),
  start_dt DATE,
  end_dt DATE,
  is_active VARCHAR(1),
  insert_dt DATE,
  source_system VARCHAR(100),
  source_entity VARCHAR(100)
);

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_dim_employees_scd()
LANGUAGE plpgsql
AS   $$
DECLARE
  rec bl_cl.dim_employees_scd_type;
  rows_affected INT := 0;
  temp_rows INT;
  existing_employee VARCHAR(100);
  existing_surr_id BIGINT;
  cur CURSOR FOR SELECT * FROM bl_cl.func_get_employees_scd_dm_data();
BEGIN
  
  INSERT INTO bl_dm.dim_employees_scd (employee_surr_id, employee_src_id, employee, start_dt, end_dt, is_active, insert_dt, source_system, source_entity)
  VALUES (nextval('bl_dm.seq_dim_employees_scd'), 'n.a.', 'n.a.', '1990-01-01'::DATE, '9999-12-31'::DATE, 'Y', CURRENT_DATE, 'MANUAL', 'MANUAL')
  ON CONFLICT (employee_src_id, start_dt) DO NOTHING;
  GET DIAGNOSTICS temp_rows = ROW_COUNT;
  rows_affected := rows_affected + temp_rows;

  OPEN cur;
  LOOP
      FETCH cur INTO rec;
      EXIT WHEN NOT FOUND;

      IF rec.employee_src_id = 'n.a.' THEN
          CONTINUE;
      END IF;

      
      SELECT employee_surr_id, COALESCE(employee, 'n.a.') INTO existing_surr_id, existing_employee
      FROM bl_dm.dim_employees_scd
      WHERE employee_src_id = rec.employee_src_id
        AND source_system = rec.source_system
        AND source_entity = rec.source_entity
        AND is_active = 'Y';

      IF FOUND THEN
          IF COALESCE(existing_employee, 'n.a.') <> COALESCE(rec.employee, 'n.a.') THEN
              
              EXECUTE 'UPDATE bl_dm.dim_employees_scd
                       SET end_dt = CURRENT_DATE - INTERVAL ''1 day'',
                           is_active = ''N''
                       WHERE employee_surr_id = $1'
              USING existing_surr_id;
              GET DIAGNOSTICS temp_rows = ROW_COUNT;
              rows_affected := rows_affected + temp_rows;

              
              INSERT INTO bl_dm.dim_employees_scd (employee_surr_id, employee_src_id, employee, start_dt, end_dt, is_active, insert_dt, source_system, source_entity)
              VALUES (nextval('bl_dm.seq_dim_employees_scd'), rec.employee_src_id, rec.employee, CURRENT_DATE, '9999-12-31'::DATE, 'Y', CURRENT_DATE, rec.source_system, rec.source_entity)
              ON CONFLICT (employee_src_id, start_dt) DO NOTHING;
              GET DIAGNOSTICS temp_rows = ROW_COUNT;
              rows_affected := rows_affected + temp_rows;
          END IF;
      ELSE
          
          INSERT INTO bl_dm.dim_employees_scd (employee_surr_id, employee_src_id, employee, start_dt, end_dt, is_active, insert_dt, source_system, source_entity)
          VALUES (nextval('bl_dm.seq_dim_employees_scd'), rec.employee_src_id, rec.employee, '1990-01-01'::DATE, '9999-12-31'::DATE, 'Y', CURRENT_DATE, rec.source_system, rec.source_entity)
          ON CONFLICT (employee_src_id, start_dt) DO NOTHING;
          GET DIAGNOSTICS temp_rows = ROW_COUNT;
          rows_affected := rows_affected + temp_rows;
      END IF;
  END LOOP;
  CLOSE cur;

  CALL bl_cl.proc_insert_log('proc_load_dim_employees_scd', rows_affected, 'Success: DIM_EMPLOYEES_SCD loaded');
EXCEPTION
  WHEN OTHERS THEN
      CALL bl_cl.proc_insert_log('proc_load_dim_employees_scd', 0, 'Error: ' || SQLERRM);
      RAISE;
END;
$$;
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