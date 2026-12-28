-- Simulates a second delivery: one new sale by an employee who changed their name.
-- Runs in a transaction and rolls back, so the warehouse is left unchanged.
BEGIN;
CREATE TEMP TABLE before_load AS
SELECT COUNT(*) AS fact_rows FROM bl_dm.fct_sales_dd;

INSERT INTO sa_standard_sales.src_standard_sales (
    sale_id, station_code, state, city, capital, order_id, employee_doc_id, employee, product, subcategory,
    category, client_doc_id, client, sale_date_time, product_cost, discount_amount, amount, total, form_of_payment)
SELECT 'TEST-1', station_code, state, city, capital, 'TEST-1', employee_doc_id, 'Renamed Employee', product, subcategory,
    category, client_doc_id, client, '2020-01-15 12:00:00', product_cost, discount_amount, amount, total, form_of_payment
FROM sa_standard_sales.src_standard_sales
WHERE employee_doc_id = 'EMP1'
LIMIT 1;

SET LOCAL client_min_messages = warning;
CALL bl_cl.proc_run_etl();
SET LOCAL client_min_messages = notice;

DO $$
BEGIN
    ASSERT (SELECT COUNT(*) FROM bl_dm.fct_sales_dd) = (SELECT fact_rows + 1 FROM before_load),
        'incremental load should add exactly one fact row';
    ASSERT (SELECT COUNT(*) FROM bl_dm.fct_sales_dd_202001) = 1, 'new monthly partition should hold the new row';
    ASSERT (SELECT COUNT(*) FROM bl_dm.dim_employees_scd WHERE employee_src_id = 'EMP1') = 2,
        'SCD2 should keep the old and the new version';
    ASSERT (SELECT employee FROM bl_dm.dim_employees_scd WHERE employee_src_id = 'EMP1' AND is_active = 'Y') = 'Renamed Employee',
        'the new version should be active';
    RAISE NOTICE 'Incremental and SCD2 test passed';
END;
$$;
ROLLBACK;
