-- Full ETL run in dependency order. Safe to run repeatedly.
CREATE OR REPLACE PROCEDURE bl_cl.proc_run_etl()
LANGUAGE plpgsql
AS $$
BEGIN
    CALL bl_cl.proc_load_staging();
    -- Fresh statistics: without them the planner treats just-loaded tables as empty and picks slow plans.
    ANALYZE sa_self_service_sales.src_self_service_sales;
    ANALYZE sa_standard_sales.src_standard_sales;

    CALL bl_cl.proc_load_ce_stations();
    CALL bl_cl.proc_load_ce_clients();
    CALL bl_cl.proc_load_ce_employees_scd();
    CALL bl_cl.proc_load_ce_payments();
    CALL bl_cl.proc_load_ce_product_categories();
    CALL bl_cl.proc_load_ce_product_subcategories();
    CALL bl_cl.proc_load_ce_products();
    ANALYZE bl_3nf.ce_stations;
    ANALYZE bl_3nf.ce_clients;
    ANALYZE bl_3nf.ce_products;
    ANALYZE bl_3nf.ce_sales;
    CALL bl_cl.proc_load_ce_sales_incremental();
    ANALYZE bl_3nf.ce_sales;

    CALL bl_cl.proc_load_dim_dates();
    CALL bl_cl.proc_load_dim_stations();
    CALL bl_cl.proc_load_dim_clients();
    CALL bl_cl.proc_load_dim_payment_forms();
    CALL bl_cl.proc_load_dim_products();
    CALL bl_cl.proc_load_dim_employees_scd();
    CALL bl_cl.proc_load_fct_sales_dm_incremental();
END;
$$;
