

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_fct_sales_dm_incremental()
LANGUAGE plpgsql AS $procedure$
DECLARE
    rows_affected INT := 0;
    total_rows INT := 0;
    last_load_date DATE;
    min_month DATE;
    max_month DATE;
    current_month DATE;
    detach_month DATE;
    month DATE;
    partition_name TEXT;
BEGIN

    --memory boost
    SET work_mem = '128MB';
    SET max_parallel_workers_per_gather = 8;

    
    SELECT MAX(log_datetime)::DATE INTO last_load_date FROM bl_cl.log_etl WHERE procedure_name = 'proc_load_fct_sales_dm_incremental';
    IF last_load_date IS NULL THEN last_load_date := '1900-01-01'::DATE; END IF;  

    
    FOR partition_name IN SELECT relname FROM pg_class WHERE relname LIKE 'fct_sales_dd_%' AND relkind = 'r' LOOP
        EXECUTE 'ALTER TABLE bl_dm.fct_sales_dd DETACH PARTITION bl_dm.' || partition_name || ';';
        EXECUTE 'DROP TABLE bl_dm.' || partition_name || ';';
    END LOOP;
    TRUNCATE bl_dm.fct_sales_dd;

    
    SELECT DATE_TRUNC('month', MIN(sale_dt)), DATE_TRUNC('month', MAX(sale_dt)) INTO min_month, max_month
    FROM bl_3nf.ce_sales WHERE (insert_dt > last_load_date OR update_dt > last_load_date) AND sale_dt >= '2000-01-01'::DATE;

    IF min_month IS NULL THEN
        CALL bl_cl.proc_insert_log('proc_load_fct_sales_dm_incremental', 0, 'No new data');
        RETURN;
    END IF;

    current_month := max_month;
    detach_month := current_month - INTERVAL '3 months';

    
    ALTER TABLE bl_dm.fct_sales_dd SET UNLOGGED;
    ALTER TABLE bl_dm.fct_sales_dd DISABLE TRIGGER ALL;
    DROP INDEX IF EXISTS idx_fct_sales_dd_event_dt;
    ALTER TABLE bl_dm.fct_sales_dd DROP CONSTRAINT IF EXISTS fk_fct_sales_dd_station;
    ALTER TABLE bl_dm.fct_sales_dd DROP CONSTRAINT IF EXISTS fk_fct_sales_dd_employee;
    ALTER TABLE bl_dm.fct_sales_dd DROP CONSTRAINT IF EXISTS fk_fct_sales_dd_client;
    ALTER TABLE bl_dm.fct_sales_dd DROP CONSTRAINT IF EXISTS fk_fct_sales_dd_product;
    ALTER TABLE bl_dm.fct_sales_dd DROP CONSTRAINT IF EXISTS fk_fct_sales_dd_payment_form;
    ALTER TABLE bl_dm.fct_sales_dd DROP CONSTRAINT IF EXISTS fk_fct_sales_dd_date;

    -- Pre-stage delta data
    CREATE TEMP TABLE temp_staged_sales AS
    SELECT
        s.sale_dt AS event_dt,
        ds.station_surr_id,
        de.employee_surr_id,
        dc.client_surr_id,
        dp.product_surr_id,
        dpf.payment_form_surr_id,
        dd.date_id,
        s.sale_src_id AS order_src_id,
        s.sale_dt AS sale_date,
        s.product_cost,
        s.discount_amount,
        s.amount,
        s.total,
        (s.total - s.product_cost) AS unit_profit,
        CURRENT_DATE AS insert_dt,
        CURRENT_DATE AS update_dt
    FROM bl_3nf.ce_sales s
    INNER JOIN bl_3nf.ce_stations cs ON s.station_id = cs.station_id
    INNER JOIN bl_dm.dim_stations ds ON cs.station_src_id = ds.station_src_id
    INNER JOIN bl_3nf.ce_employees_scd ce ON s.employee_id = ce.employee_id AND s.sale_dt BETWEEN ce.start_dt AND ce.end_dt
    INNER JOIN bl_dm.dim_employees_scd de ON ce.employee_src_id = de.employee_src_id AND s.sale_dt BETWEEN de.start_dt AND de.end_dt
    INNER JOIN bl_3nf.ce_clients cc ON s.client_id = cc.client_id
    INNER JOIN bl_dm.dim_clients dc ON cc.client_src_id = dc.client_src_id
    INNER JOIN bl_3nf.ce_products cp ON s.product_id = cp.product_id
    INNER JOIN bl_dm.dim_products dp ON cp.product_src_id = dp.product_src_id
    INNER JOIN bl_3nf.ce_payments cpf ON s.payment_id = cpf.payment_id
    INNER JOIN bl_dm.dim_payment_forms dpf ON cpf.payment_src_id = dpf.payment_form_src_id
    INNER JOIN bl_dm.dim_dates dd ON s.sale_dt = dd.full_date
    WHERE (s.insert_dt > last_load_date OR s.update_dt > last_load_date) AND s.sale_dt >= '2000-01-01'::DATE;

    
    FOR month IN SELECT generate_series(min_month, max_month, '1 month'::interval)::date LOOP
        partition_name := 'fct_sales_dd_' || TO_CHAR(month, 'YYYYMM');
        IF NOT EXISTS (SELECT 1 FROM pg_class WHERE relname = partition_name) THEN
            EXECUTE 'CREATE TABLE bl_dm.' || partition_name || ' PARTITION OF bl_dm.fct_sales_dd FOR VALUES FROM (''' || month || ''') TO (''' || (month + INTERVAL '1 month') || ''');';
        END IF;

        EXECUTE 'INSERT INTO bl_dm.' || partition_name || '
            (event_dt, station_surr_id, employee_surr_id, client_surr_id, product_surr_id, payment_form_surr_id, date_id, order_src_id, sale_date, product_cost, discount_amount, amount, total, unit_profit, insert_dt, update_dt)
            SELECT * FROM temp_staged_sales
            WHERE event_dt >= ''' || month || '''::DATE AND event_dt < ''' || (month + INTERVAL '1 month') || '''::DATE
            ON CONFLICT DO NOTHING;';
        GET DIAGNOSTICS rows_affected = ROW_COUNT;
        total_rows := total_rows + rows_affected;
        CALL bl_cl.proc_insert_log('proc_load_fct_sales_dm_incremental_month', rows_affected, 'Month ' || month || ' loaded');
    END LOOP;

    DROP TABLE temp_staged_sales;

    
    FOR month IN SELECT generate_series(min_month - INTERVAL '6 months', detach_month - INTERVAL '1 month', '1 month'::interval)::date LOOP
        partition_name := 'fct_sales_dd_' || TO_CHAR(month, 'YYYYMM');
        IF EXISTS (SELECT 1 FROM pg_class WHERE relname = partition_name) THEN
            EXECUTE 'ALTER TABLE bl_dm.fct_sales_dd DETACH PARTITION bl_dm.' || partition_name || ';';
            EXECUTE 'DROP TABLE bl_dm.' || partition_name || ';';
        END IF;
    END LOOP;

    
    ALTER TABLE bl_dm.fct_sales_dd SET LOGGED;
    ALTER TABLE bl_dm.fct_sales_dd ENABLE TRIGGER ALL;
    CREATE INDEX IF NOT EXISTS idx_fct_sales_dd_event_dt ON bl_dm.fct_sales_dd (event_dt);
    ALTER TABLE bl_dm.fct_sales_dd ADD CONSTRAINT fk_fct_sales_dd_station FOREIGN KEY (station_surr_id) REFERENCES bl_dm.dim_stations(station_surr_id);
    ALTER TABLE bl_dm.fct_sales_dd ADD CONSTRAINT fk_fct_sales_dd_employee FOREIGN KEY (employee_surr_id) REFERENCES bl_dm.dim_employees_scd(employee_surr_id);
    ALTER TABLE bl_dm.fct_sales_dd ADD CONSTRAINT fk_fct_sales_dd_client FOREIGN KEY (client_surr_id) REFERENCES bl_dm.dim_clients(client_surr_id);
    ALTER TABLE bl_dm.fct_sales_dd ADD CONSTRAINT fk_fct_sales_dd_product FOREIGN KEY (product_surr_id) REFERENCES bl_dm.dim_products(product_surr_id);
    ALTER TABLE bl_dm.fct_sales_dd ADD CONSTRAINT fk_fct_sales_dd_payment_form FOREIGN KEY (payment_form_surr_id) REFERENCES bl_dm.dim_payment_forms(payment_form_surr_id);
    ALTER TABLE bl_dm.fct_sales_dd ADD CONSTRAINT fk_fct_sales_dd_date FOREIGN KEY (date_id) REFERENCES bl_dm.dim_dates(date_id);

    CALL bl_cl.proc_insert_log('proc_load_fct_sales_dm_incremental', total_rows, 'Success: Load complete');
EXCEPTION WHEN OTHERS THEN
    CALL bl_cl.proc_insert_log('proc_load_fct_sales_dm_incremental', 0, 'Error: ' || SQLERRM);
    RAISE;
END;
$procedure$;