-- Incremental load of the monthly partitioned fact table.
-- Every month touched since the last successful load is rebuilt from 3NF, so the
-- procedure can be re-run safely and months without changes are left alone.
CREATE OR REPLACE PROCEDURE bl_cl.proc_load_fct_sales_dm_incremental()
LANGUAGE plpgsql
AS $$
DECLARE
    rows_affected INT := 0;
    total_rows INT := 0;
    last_load_date DATE;
    load_month DATE;
    partition_name TEXT;
BEGIN
    SET LOCAL work_mem = '128MB';

    SELECT COALESCE(MAX(log_datetime)::DATE, '1900-01-01'::DATE) INTO last_load_date
    FROM bl_cl.log_etl
    WHERE procedure_name = 'proc_load_fct_sales_dm_incremental' AND log_message LIKE 'Success%';

    -- insert_dt/update_dt have day precision, so >= is needed not to miss rows
    -- that arrived later on the day of the previous load.
    FOR load_month IN
        SELECT DISTINCT DATE_TRUNC('month', sale_dt)::DATE
        FROM bl_3nf.ce_sales
        WHERE insert_dt >= last_load_date OR update_dt >= last_load_date
        ORDER BY 1
    LOOP
        partition_name := 'fct_sales_dd_' || TO_CHAR(load_month, 'YYYYMM');

        EXECUTE format(
            'CREATE TABLE IF NOT EXISTS bl_dm.%I PARTITION OF bl_dm.fct_sales_dd FOR VALUES FROM (%L) TO (%L)',
            partition_name, load_month, (load_month + INTERVAL '1 month')::DATE);
        EXECUTE format('TRUNCATE TABLE bl_dm.%I', partition_name);

        -- Business keys repeat across source systems (e.g. 'Cash' exists in both),
        -- so dimensions must be joined on the key AND the source, otherwise facts are multiplied.
        INSERT INTO bl_dm.fct_sales_dd (
            event_dt, station_surr_id, employee_surr_id, client_surr_id, product_surr_id,
            payment_form_surr_id, date_id, order_src_id, sale_date, product_cost,
            discount_amount, amount, total, unit_profit, insert_dt, update_dt)
        SELECT
            s.sale_dt,
            COALESCE(ds.station_surr_id, -1),
            COALESCE(de.employee_surr_id, -1),
            COALESCE(dc.client_surr_id, -1),
            COALESCE(dp.product_surr_id, -1),
            COALESCE(dpf.payment_form_surr_id, -1),
            COALESCE(dd.date_id, -1),
            s.sale_src_id,
            s.sale_dt,
            s.product_cost,
            s.discount_amount,
            s.amount,
            s.total,
            s.total - s.product_cost,
            CURRENT_DATE,
            CURRENT_DATE
        FROM bl_3nf.ce_sales s
        JOIN bl_3nf.ce_stations cs ON s.station_id = cs.station_id
        LEFT JOIN bl_dm.dim_stations ds
            ON (ds.station_src_id, ds.source_system, ds.source_entity) = (cs.station_src_id, cs.source_system, cs.source_entity)
        JOIN bl_3nf.ce_employees_scd ce ON s.employee_id = ce.employee_id
        LEFT JOIN bl_dm.dim_employees_scd de
            ON (de.employee_src_id, de.source_system, de.source_entity) = (ce.employee_src_id, ce.source_system, ce.source_entity)
            AND s.sale_dt BETWEEN de.start_dt AND de.end_dt
        JOIN bl_3nf.ce_clients cc ON s.client_id = cc.client_id
        LEFT JOIN bl_dm.dim_clients dc
            ON (dc.client_src_id, dc.source_system, dc.source_entity) = (cc.client_src_id, cc.source_system, cc.source_entity)
        JOIN bl_3nf.ce_products cp ON s.product_id = cp.product_id
        LEFT JOIN bl_dm.dim_products dp
            ON (dp.product_src_id, dp.source_system, dp.source_entity) = (cp.product_src_id, cp.source_system, cp.source_entity)
        JOIN bl_3nf.ce_payments cpf ON s.payment_id = cpf.payment_id
        LEFT JOIN bl_dm.dim_payment_forms dpf
            ON (dpf.payment_form_src_id, dpf.source_system, dpf.source_entity) = (cpf.payment_src_id, cpf.source_system, cpf.source_entity)
        LEFT JOIN bl_dm.dim_dates dd ON s.sale_dt = dd.full_date
        WHERE s.sale_dt >= load_month AND s.sale_dt < load_month + INTERVAL '1 month';

        GET DIAGNOSTICS rows_affected = ROW_COUNT;
        total_rows := total_rows + rows_affected;
        CALL bl_cl.proc_insert_log('proc_load_fct_sales_dm_incremental_month', rows_affected, 'Month ' || load_month || ' loaded');
    END LOOP;

    CALL bl_cl.proc_insert_log('proc_load_fct_sales_dm_incremental', total_rows, 'Success: Load complete');
END;
$$;
