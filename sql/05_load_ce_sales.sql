-- Incremental load of sales into 3NF.

CREATE OR REPLACE PROCEDURE bl_cl.proc_load_ce_sales_incremental()
 LANGUAGE plpgsql
AS $procedure$
DECLARE
    rows_affected INT := 0;
    temp_rows INT;
    last_load_date DATE;
BEGIN
    SELECT MAX(log_datetime)::DATE INTO last_load_date FROM bl_cl.log_etl
    WHERE procedure_name = 'proc_load_ce_sales_incremental' AND log_message LIKE 'Success%';
    -- insert_dt has day precision, so the last loaded day is read again (>=); ON CONFLICT skips known rows.
    IF last_load_date IS NULL THEN last_load_date := '1900-01-01'::DATE; END IF;

    INSERT INTO bl_3nf.ce_sales (sale_src_id, station_id, employee_id, payment_id, client_id, product_id, sale_dt, amount, discount_amount, product_cost, total, insert_dt, update_dt, source_system, source_entity)
    SELECT COALESCE(src.sale_id, 'n.a.' || ROW_NUMBER() OVER ()), COALESCE(tgt_stat.station_id, -1), -1, COALESCE(tgt_pay.payment_id, -1),
           COALESCE(tgt_cli.client_id, -1), COALESCE(tgt_prod.product_id, -1), COALESCE((src.sale_date_time::TIMESTAMP)::DATE, '1900-01-01'::DATE),
           COALESCE(REPLACE(src.amount, ',', '.')::NUMERIC(10,2), 0), COALESCE(REPLACE(src.discount_amount, ',', '.')::NUMERIC(10,2), 0),
           COALESCE(REPLACE(src.product_cost, ',', '.')::NUMERIC(10,2), 0), COALESCE(REPLACE(src.total, ',', '.')::NUMERIC(10,2), 0),
           CURRENT_DATE, CURRENT_DATE, 'SA_SELF_SERVICE_SALES', 'SRC_SELF_SERVICE_SALES'
    FROM sa_self_service_sales.src_self_service_sales src
    LEFT JOIN bl_3nf.ce_stations tgt_stat ON (src.station_code || src.state) = tgt_stat.station_src_id
       AND tgt_stat.source_system = 'SA_SELF_SERVICE_SALES' AND tgt_stat.source_entity = 'SRC_SELF_SERVICE_SALES'
    LEFT JOIN bl_3nf.ce_payments tgt_pay ON src.form_of_payment = tgt_pay.payment_src_id
       AND tgt_pay.source_system = 'SA_SELF_SERVICE_SALES' AND tgt_pay.source_entity = 'SRC_SELF_SERVICE_SALES'
    LEFT JOIN bl_3nf.ce_clients tgt_cli ON src.client_doc_id = tgt_cli.client_src_id
       AND tgt_cli.source_system = 'SA_SELF_SERVICE_SALES' AND tgt_cli.source_entity = 'SRC_SELF_SERVICE_SALES'
    LEFT JOIN bl_3nf.ce_products tgt_prod ON src.product = tgt_prod.product_src_id
       AND tgt_prod.source_system = 'SA_SELF_SERVICE_SALES' AND tgt_prod.source_entity = 'SRC_SELF_SERVICE_SALES'
    LEFT JOIN bl_3nf.ce_sales existing ON src.sale_id = existing.sale_src_id AND existing.source_system = 'SA_SELF_SERVICE_SALES'
    WHERE src.insert_dt::DATE >= last_load_date AND existing.sale_id IS NULL
    ON CONFLICT (sale_src_id, source_system, source_entity) DO NOTHING;
    GET DIAGNOSTICS temp_rows = ROW_COUNT;
    rows_affected := rows_affected + temp_rows;

    INSERT INTO bl_3nf.ce_sales (sale_src_id, station_id, employee_id, payment_id, client_id, product_id, sale_dt, amount, discount_amount, product_cost, total, insert_dt, update_dt, source_system, source_entity)
    SELECT COALESCE(src.sale_id, 'n.a.' || ROW_NUMBER() OVER ()), COALESCE(tgt_stat.station_id, -1), COALESCE(tgt_emp.employee_id, -1),
           COALESCE(tgt_pay.payment_id, -1), COALESCE(tgt_cli.client_id, -1), COALESCE(tgt_prod.product_id, -1),
           COALESCE((src.sale_date_time::TIMESTAMP)::DATE, '1900-01-01'::DATE), COALESCE(REPLACE(src.amount, ',', '.')::NUMERIC(10,2), 0),
           COALESCE(REPLACE(src.discount_amount, ',', '.')::NUMERIC(10,2), 0), COALESCE(REPLACE(src.product_cost, ',', '.')::NUMERIC(10,2), 0),
           COALESCE(REPLACE(src.total, ',', '.')::NUMERIC(10,2), 0), CURRENT_DATE, CURRENT_DATE,
           'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
    FROM sa_standard_sales.src_standard_sales src
    LEFT JOIN bl_3nf.ce_stations tgt_stat ON (src.station_code || src.state) = tgt_stat.station_src_id
       AND tgt_stat.source_system = 'SA_STANDARD_SALES' AND tgt_stat.source_entity = 'SRC_STANDARD_SALES'
    LEFT JOIN bl_3nf.ce_employees_scd tgt_emp ON src.employee_doc_id = tgt_emp.employee_src_id
       AND tgt_emp.source_system = 'SA_STANDARD_SALES' AND tgt_emp.source_entity = 'SRC_STANDARD_SALES'
       AND COALESCE((src.sale_date_time::TIMESTAMP)::DATE, '1900-01-01'::DATE) BETWEEN tgt_emp.start_dt AND tgt_emp.end_dt
    LEFT JOIN bl_3nf.ce_payments tgt_pay ON src.form_of_payment = tgt_pay.payment_src_id
       AND tgt_pay.source_system = 'SA_STANDARD_SALES' AND tgt_pay.source_entity = 'SRC_STANDARD_SALES'
    LEFT JOIN bl_3nf.ce_clients tgt_cli ON src.client_doc_id = tgt_cli.client_src_id
       AND tgt_cli.source_system = 'SA_STANDARD_SALES' AND tgt_cli.source_entity = 'SRC_STANDARD_SALES'
    LEFT JOIN bl_3nf.ce_products tgt_prod ON src.product = tgt_prod.product_src_id
       AND tgt_prod.source_system = 'SA_STANDARD_SALES' AND tgt_prod.source_entity = 'SRC_STANDARD_SALES'
    LEFT JOIN bl_3nf.ce_sales existing ON src.sale_id = existing.sale_src_id AND existing.source_system = 'SA_STANDARD_SALES'
    WHERE src.insert_dt::DATE >= last_load_date AND existing.sale_id IS NULL
    ON CONFLICT (sale_src_id, source_system, source_entity) DO NOTHING;
    GET DIAGNOSTICS temp_rows = ROW_COUNT;
    rows_affected := rows_affected + temp_rows;

    CALL bl_cl.proc_insert_log('proc_load_ce_sales_incremental', rows_affected, 'Success: CE_SALES loaded incrementally');
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.proc_insert_log('proc_load_ce_sales_incremental', 0, 'Error: ' || SQLERRM);
        RAISE;
END;
$procedure$
;
