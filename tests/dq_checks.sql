-- Data quality checks. Any failed check raises an error, so psql exits with a non-zero code.
DO $$
DECLARE
    src_rows BIGINT; nf_rows BIGINT; dm_rows BIGINT;
    src_sum NUMERIC; nf_sum NUMERIC; dm_sum NUMERIC;
BEGIN
    SELECT COUNT(*), SUM(REPLACE(total, ',', '.')::NUMERIC(10,2)) INTO src_rows, src_sum
    FROM (SELECT total FROM sa_self_service_sales.src_self_service_sales
          UNION ALL
          SELECT total FROM sa_standard_sales.src_standard_sales) s;
    SELECT COUNT(*), SUM(total) INTO nf_rows, nf_sum FROM bl_3nf.ce_sales;
    SELECT COUNT(*), SUM(total) INTO dm_rows, dm_sum FROM bl_dm.fct_sales_dd;

    ASSERT src_rows > 0, 'staging is empty';
    ASSERT src_rows = nf_rows AND nf_rows = dm_rows,
        format('row counts differ: staging %s, 3NF %s, DM %s', src_rows, nf_rows, dm_rows);
    ASSERT src_sum = nf_sum AND nf_sum = dm_sum,
        format('total sales differ: staging %s, 3NF %s, DM %s', src_sum, nf_sum, dm_sum);

    ASSERT NOT EXISTS (
        SELECT 1 FROM bl_3nf.ce_sales
        WHERE -1 IN (station_id, product_id, client_id, payment_id)
           OR (employee_id = -1 AND source_system = 'SA_STANDARD_SALES')
    ), 'sales with an unresolved dimension in 3NF';
    ASSERT NOT EXISTS (
        SELECT 1 FROM bl_dm.fct_sales_dd
        WHERE -1 IN (station_surr_id, employee_surr_id, product_surr_id, client_surr_id, payment_form_surr_id, date_id)
    ), 'facts with an unresolved dimension in DM';

    ASSERT NOT EXISTS (
        SELECT 1 FROM bl_dm.dim_employees_scd
        GROUP BY employee_src_id, source_system
        HAVING COUNT(*) FILTER (WHERE is_active = 'Y') <> 1
    ), 'employee without exactly one active SCD2 version';

    RAISE NOTICE 'DQ checks passed: % rows, total sales %', dm_rows, dm_sum;
END;
$$;
