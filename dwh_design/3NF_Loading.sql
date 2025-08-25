CREATE SCHEMA IF NOT EXISTS bl_3nf;

CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_stations START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_clients START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_employees START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_payments START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_product_categories START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_product_subcategories START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_products START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_sales START WITH 1;

CREATE TABLE IF NOT EXISTS bl_3nf.ce_stations (
    station_id BIGINT NOT NULL DEFAULT nextval('bl_3nf.seq_ce_stations'),
    station_src_id VARCHAR(100) NOT NULL,
    capital VARCHAR(5) NOT NULL,
    state VARCHAR(100) NOT NULL,
    city VARCHAR(100) NOT NULL,
    insert_dt DATE NOT NULL,
    update_dt DATE NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    source_entity VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ce_stations PRIMARY KEY (station_id),
    CONSTRAINT uniq_ce_stations_src UNIQUE (station_src_id, source_system, source_entity)
);

CREATE TABLE IF NOT EXISTS bl_3nf.ce_clients (
    client_id BIGINT NOT NULL DEFAULT nextval('bl_3nf.seq_ce_clients'),
    client_src_id VARCHAR(100) NOT NULL,
    client VARCHAR(100) NOT NULL,
    client_doc_id VARCHAR(100) NOT NULL,
    insert_dt DATE NOT NULL,
    update_dt DATE NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    source_entity VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ce_clients PRIMARY KEY (client_id),
    CONSTRAINT uniq_ce_clients_src UNIQUE (client_src_id, source_system, source_entity)
);

CREATE TABLE IF NOT EXISTS bl_3nf.ce_employees_scd (
    employee_id BIGINT NOT NULL DEFAULT nextval('bl_3nf.seq_ce_employees'),
    employee_src_id VARCHAR(100) NOT NULL,
    employee VARCHAR(100) NOT NULL,
    employee_doc_id VARCHAR(100) NOT NULL,
    start_dt DATE NOT NULL,
    end_dt DATE NOT NULL,
    is_active CHAR(1) NOT NULL,
    insert_dt DATE NOT NULL,
    update_dt DATE NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    source_entity VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ce_employees_scd PRIMARY KEY (employee_id)
);

CREATE TABLE IF NOT EXISTS bl_3nf.ce_payments (
    payment_id BIGINT NOT NULL DEFAULT nextval('bl_3nf.seq_ce_payments'),
    payment_src_id VARCHAR(100) NOT NULL,
    form_of_payment VARCHAR(100) NOT NULL,
    insert_dt DATE NOT NULL,
    update_dt DATE NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    source_entity VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ce_payments PRIMARY KEY (payment_id),
    CONSTRAINT uniq_ce_payments_src UNIQUE (payment_src_id, source_system, source_entity)
);

CREATE TABLE IF NOT EXISTS bl_3nf.ce_product_categories (
    category_id BIGINT NOT NULL DEFAULT nextval('bl_3nf.seq_ce_product_categories'),
    category_src_id VARCHAR(100) NOT NULL,
    category VARCHAR(100) NOT NULL,
    insert_dt DATE NOT NULL,
    update_dt DATE NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    source_entity VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ce_product_categories PRIMARY KEY (category_id),
    CONSTRAINT uniq_ce_product_categories_src UNIQUE (category_src_id, source_system, source_entity)
);

CREATE TABLE IF NOT EXISTS bl_3nf.ce_product_subcategories (
    subcategory_id BIGINT NOT NULL DEFAULT nextval('bl_3nf.seq_ce_product_subcategories'),
    subcategory_src_id VARCHAR(100) NOT NULL,
    subcategory VARCHAR(100) NOT NULL,
    category_id BIGINT NOT NULL,
    insert_dt DATE NOT NULL,
    update_dt DATE NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    source_entity VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ce_product_subcategories PRIMARY KEY (subcategory_id),
    CONSTRAINT uniq_ce_product_subcategories_src UNIQUE (subcategory_src_id, source_system, source_entity),
    CONSTRAINT fk_ce_product_subcategories_category FOREIGN KEY (category_id) REFERENCES bl_3nf.ce_product_categories (category_id)
);

CREATE TABLE IF NOT EXISTS bl_3nf.ce_products (
    product_id BIGINT NOT NULL DEFAULT nextval('bl_3nf.seq_ce_products'),
    product_src_id VARCHAR(200) NOT NULL,
    product VARCHAR(200) NOT NULL,
    subcategory_id BIGINT NOT NULL,
    insert_dt DATE NOT NULL,
    update_dt DATE NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    source_entity VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ce_products PRIMARY KEY (product_id),
    CONSTRAINT uniq_ce_products_src UNIQUE (product_src_id, source_system, source_entity),
    CONSTRAINT fk_ce_products_subcategory FOREIGN KEY (subcategory_id) REFERENCES bl_3nf.ce_product_subcategories (subcategory_id)
);

CREATE TABLE IF NOT EXISTS bl_3nf.ce_sales (
    sale_id BIGINT NOT NULL DEFAULT nextval('bl_3nf.seq_ce_sales'),
    sale_src_id VARCHAR(100) NOT NULL,
    station_id BIGINT NOT NULL,
    employee_id BIGINT NOT NULL,
    payment_id BIGINT NOT NULL,
    client_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    sale_dt DATE NOT NULL,
    amount NUMERIC(10,2) NOT NULL,
    discount_amount NUMERIC(10,2) NOT NULL,
    product_cost NUMERIC(10,2) NOT NULL,
    total NUMERIC(10,2) NOT NULL,
    insert_dt DATE NOT NULL,
    update_dt DATE NOT NULL,
    source_system VARCHAR(100) NOT NULL,
    source_entity VARCHAR(100) NOT NULL,
    CONSTRAINT pk_ce_sales PRIMARY KEY (sale_id),
    CONSTRAINT uniq_ce_sales_src UNIQUE (sale_src_id, source_system, source_entity),
    CONSTRAINT fk_ce_sales_station FOREIGN KEY (station_id) REFERENCES bl_3nf.ce_stations (station_id),
    CONSTRAINT fk_ce_sales_employee FOREIGN KEY (employee_id) REFERENCES bl_3nf.ce_employees_scd (employee_id),
    CONSTRAINT fk_ce_sales_payment FOREIGN KEY (payment_id) REFERENCES bl_3nf.ce_payments (payment_id),
    CONSTRAINT fk_ce_sales_client FOREIGN KEY (client_id) REFERENCES bl_3nf.ce_clients (client_id),
    CONSTRAINT fk_ce_sales_product FOREIGN KEY (product_id) REFERENCES bl_3nf.ce_products (product_id)
);

INSERT INTO bl_3nf.ce_stations (station_id, station_src_id, capital, state, city, insert_dt, update_dt, source_system, source_entity)
VALUES (-1, 'n.a.', 'N', 'n.a.', 'n.a.', '1900-01-01', '1900-01-01', 'MANUAL', 'MANUAL')
ON CONFLICT (station_id) DO NOTHING;

INSERT INTO bl_3nf.ce_clients (client_id, client_src_id, client, client_doc_id, insert_dt, update_dt, source_system, source_entity)
VALUES (-1, 'n.a.', 'n.a.', 'n.a.', '1900-01-01', '1900-01-01', 'MANUAL', 'MANUAL')
ON CONFLICT (client_id) DO NOTHING;

INSERT INTO bl_3nf.ce_employees_scd (employee_id, employee_src_id, employee, employee_doc_id, start_dt, end_dt, is_active, insert_dt, update_dt, source_system, source_entity)
VALUES (-1, 'n.a.', 'n.a.', 'n.a.', '1900-01-01', '9999-12-31', 'Y', '1900-01-01', '1900-01-01', 'MANUAL', 'MANUAL')
ON CONFLICT (employee_id) DO NOTHING;

INSERT INTO bl_3nf.ce_payments (payment_id, payment_src_id, form_of_payment, insert_dt, update_dt, source_system, source_entity)
VALUES (-1, 'n.a.', 'n.a.', '1900-01-01', '1900-01-01', 'MANUAL', 'MANUAL')
ON CONFLICT (payment_id) DO NOTHING;

INSERT INTO bl_3nf.ce_product_categories (category_id, category_src_id, category, insert_dt, update_dt, source_system, source_entity)
VALUES (-1, 'n.a.', 'n.a.', '1900-01-01', '1900-01-01', 'MANUAL', 'MANUAL')
ON CONFLICT (category_id) DO NOTHING;

INSERT INTO bl_3nf.ce_product_subcategories (subcategory_id, subcategory_src_id, subcategory, category_id, insert_dt, update_dt, source_system, source_entity)
VALUES (-1, 'n.a.', 'n.a.', -1, '1900-01-01', '1900-01-01', 'MANUAL', 'MANUAL')
ON CONFLICT (subcategory_id) DO NOTHING;

INSERT INTO bl_3nf.ce_products (product_id, product_src_id, product, subcategory_id, insert_dt, update_dt, source_system, source_entity)
VALUES (-1, 'n.a.', 'n.a.', -1, '1900-01-01', '1900-01-01', 'MANUAL', 'MANUAL')
ON CONFLICT (product_id) DO NOTHING;

INSERT INTO bl_3nf.ce_stations (station_src_id, capital, state, city, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.station_code || src.state, 'n.a.'), 
       COALESCE(CASE WHEN LOWER(TRIM(src.capital)) = 'true' THEN 'Y' ELSE 'N' END, 'N'), 
       COALESCE(src.state, 'n.a.'), COALESCE(src.city, 'n.a.'), CURRENT_DATE, CURRENT_DATE, 
       'SA_SELF_SERVICE_SALES', 'SRC_SELF_SERVICE_SALES'
FROM (SELECT DISTINCT station_code, state, capital, city 
      FROM sa_self_service_sales.src_self_service_sales 
      WHERE station_code IS NOT NULL OR state IS NOT NULL) src
ON CONFLICT (station_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_stations (station_src_id, capital, state, city, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.station_code || src.state, 'n.a.'), 
       COALESCE(CASE WHEN LOWER(TRIM(src.capital)) = 'true' THEN 'Y' ELSE 'N' END, 'N'), 
       COALESCE(src.state, 'n.a.'), COALESCE(src.city, 'n.a.'), CURRENT_DATE, CURRENT_DATE, 
       'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
FROM (SELECT DISTINCT station_code, state, capital, city 
      FROM sa_standard_sales.src_standard_sales 
      WHERE station_code IS NOT NULL OR state IS NOT NULL) src
ON CONFLICT (station_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_clients (client_src_id, client, client_doc_id, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.client_doc_id, 'n.a.'), COALESCE(src.client, 'n.a.'), COALESCE(src.client_doc_id, 'n.a.'), 
       CURRENT_DATE, CURRENT_DATE, 'SA_SELF_SERVICE_SALES', 'SRC_SELF_SERVICE_SALES'
FROM (SELECT DISTINCT client_doc_id, client 
      FROM sa_self_service_sales.src_self_service_sales 
      WHERE client_doc_id IS NOT NULL) src
ON CONFLICT (client_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_clients (client_src_id, client, client_doc_id, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.client_doc_id, 'n.a.'), COALESCE(src.client, 'n.a.'), COALESCE(src.client_doc_id, 'n.a.'), 
       CURRENT_DATE, CURRENT_DATE, 'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
FROM (SELECT DISTINCT client_doc_id, client 
      FROM sa_standard_sales.src_standard_sales 
      WHERE client_doc_id IS NOT NULL) src
ON CONFLICT (client_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_employees_scd (employee_src_id, employee, employee_doc_id, start_dt, end_dt, is_active, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.employee_doc_id, 'n.a.'), COALESCE(src.employee, 'n.a.'), COALESCE(src.employee_doc_id, 'n.a.'),
'1900-01-01'::DATE, '9999-12-31'::DATE, 'Y', CURRENT_DATE, CURRENT_DATE,
'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
FROM (
SELECT DISTINCT employee_doc_id, employee
FROM sa_standard_sales.src_standard_sales
WHERE employee_doc_id IS NOT NULL
) src
WHERE NOT EXISTS (
SELECT 1
FROM bl_3nf.ce_employees_scd tgt
WHERE tgt.employee_src_id = src.employee_doc_id
AND tgt.source_system = 'SA_STANDARD_SALES'
AND tgt.source_entity = 'SRC_STANDARD_SALES'
AND tgt.is_active = 'Y'
AND tgt.employee = src.employee
);

INSERT INTO bl_3nf.ce_payments (payment_src_id, form_of_payment, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.form_of_payment, 'n.a.'), COALESCE(src.form_of_payment, 'n.a.'), 
       CURRENT_DATE, CURRENT_DATE, 'SA_SELF_SERVICE_SALES', 'SRC_SELF_SERVICE_SALES'
FROM (SELECT DISTINCT form_of_payment 
      FROM sa_self_service_sales.src_self_service_sales 
      WHERE form_of_payment IS NOT NULL) src
ON CONFLICT (payment_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_payments (payment_src_id, form_of_payment, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.form_of_payment, 'n.a.'), COALESCE(src.form_of_payment, 'n.a.'), 
       CURRENT_DATE, CURRENT_DATE, 'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
FROM (SELECT DISTINCT form_of_payment 
      FROM sa_standard_sales.src_standard_sales 
      WHERE form_of_payment IS NOT NULL) src
ON CONFLICT (payment_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_product_categories (category_src_id, category, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.category, 'n.a.'), COALESCE(src.category, 'n.a.'), 
       CURRENT_DATE, CURRENT_DATE, 'SA_SELF_SERVICE_SALES', 'SRC_SELF_SERVICE_SALES'
FROM (SELECT DISTINCT category 
      FROM sa_self_service_sales.src_self_service_sales 
      WHERE category IS NOT NULL) src
ON CONFLICT (category_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_product_categories (category_src_id, category, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.category, 'n.a.'), COALESCE(src.category, 'n.a.'), 
       CURRENT_DATE, CURRENT_DATE, 'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
FROM (SELECT DISTINCT category 
      FROM sa_standard_sales.src_standard_sales 
      WHERE category IS NOT NULL) src
ON CONFLICT (category_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_product_subcategories (subcategory_src_id, subcategory, category_id, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.subcategory, 'n.a.'), COALESCE(src.subcategory, 'n.a.'), 
       COALESCE(tgt.category_id, -1), CURRENT_DATE, CURRENT_DATE, 
       'SA_SELF_SERVICE_SALES', 'SRC_SELF_SERVICE_SALES'
FROM (SELECT DISTINCT subcategory, category 
      FROM sa_self_service_sales.src_self_service_sales 
      WHERE subcategory IS NOT NULL) src
LEFT JOIN bl_3nf.ce_product_categories tgt ON src.category = tgt.category_src_id 
   AND tgt.source_system = 'SA_SELF_SERVICE_SALES' 
   AND tgt.source_entity = 'SRC_SELF_SERVICE_SALES'
ON CONFLICT (subcategory_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_product_subcategories (subcategory_src_id, subcategory, category_id, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.subcategory, 'n.a.'), COALESCE(src.subcategory, 'n.a.'), 
       COALESCE(tgt.category_id, -1), CURRENT_DATE, CURRENT_DATE, 
       'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
FROM (SELECT DISTINCT subcategory, category 
      FROM sa_standard_sales.src_standard_sales 
      WHERE subcategory IS NOT NULL) src
LEFT JOIN bl_3nf.ce_product_categories tgt ON src.category = tgt.category_src_id 
   AND tgt.source_system = 'SA_STANDARD_SALES' 
   AND tgt.source_entity = 'SRC_STANDARD_SALES'
ON CONFLICT (subcategory_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_products (product_src_id, product, subcategory_id, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.product, 'n.a.'), COALESCE(src.product, 'n.a.'), 
       COALESCE(tgt.subcategory_id, -1), CURRENT_DATE, CURRENT_DATE, 
       'SA_SELF_SERVICE_SALES', 'SRC_SELF_SERVICE_SALES'
FROM (SELECT DISTINCT product, subcategory 
      FROM sa_self_service_sales.src_self_service_sales 
      WHERE product IS NOT NULL) src
LEFT JOIN bl_3nf.ce_product_subcategories tgt ON src.subcategory = tgt.subcategory_src_id 
   AND tgt.source_system = 'SA_SELF_SERVICE_SALES' 
   AND tgt.source_entity = 'SRC_SELF_SERVICE_SALES'
ON CONFLICT (product_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_products (product_src_id, product, subcategory_id, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.product, 'n.a.'), COALESCE(src.product, 'n.a.'), 
       COALESCE(tgt.subcategory_id, -1), CURRENT_DATE, CURRENT_DATE, 
       'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
FROM (SELECT DISTINCT product, subcategory 
      FROM sa_standard_sales.src_standard_sales 
      WHERE product IS NOT NULL) src
LEFT JOIN bl_3nf.ce_product_subcategories tgt ON src.subcategory = tgt.subcategory_src_id 
   AND tgt.source_system = 'SA_STANDARD_SALES' 
   AND tgt.source_entity = 'SRC_STANDARD_SALES'
ON CONFLICT (product_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_sales (sale_src_id, station_id, employee_id, payment_id, client_id, product_id, sale_dt, amount, discount_amount, product_cost, total, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.sale_id, 'n.a.'), COALESCE(tgt_stat.station_id, -1), -1, COALESCE(tgt_pay.payment_id, -1), 
       COALESCE(tgt_cli.client_id, -1), COALESCE(tgt_prod.product_id, -1), COALESCE((src.sale_date_time::TIMESTAMP)::DATE, '1900-01-01'::DATE), 
       COALESCE(REPLACE(src.amount, ',', '.')::NUMERIC(10,2), 0), COALESCE(REPLACE(src.discount_amount, ',', '.')::NUMERIC(10,2), 0), COALESCE(REPLACE(src.product_cost, ',', '.')::NUMERIC(10,2), 0), COALESCE(REPLACE(src.total, ',', '.')::NUMERIC(10,2), 0), 
       CURRENT_DATE, CURRENT_DATE, 'SA_SELF_SERVICE_SALES', 'SRC_SELF_SERVICE_SALES'
FROM sa_self_service_sales.src_self_service_sales src
LEFT JOIN bl_3nf.ce_stations tgt_stat ON (src.station_code || src.state) = tgt_stat.station_src_id 
   AND tgt_stat.source_system = 'SA_SELF_SERVICE_SALES' 
   AND tgt_stat.source_entity = 'SRC_SELF_SERVICE_SALES'
LEFT JOIN bl_3nf.ce_payments tgt_pay ON src.form_of_payment = tgt_pay.payment_src_id 
   AND tgt_pay.source_system = 'SA_SELF_SERVICE_SALES' 
   AND tgt_pay.source_entity = 'SRC_SELF_SERVICE_SALES'
LEFT JOIN bl_3nf.ce_clients tgt_cli ON src.client_doc_id = tgt_cli.client_src_id 
   AND tgt_cli.source_system = 'SA_SELF_SERVICE_SALES' 
   AND tgt_cli.source_entity = 'SRC_SELF_SERVICE_SALES'
LEFT JOIN bl_3nf.ce_products tgt_prod ON src.product = tgt_prod.product_src_id 
   AND tgt_prod.source_system = 'SA_SELF_SERVICE_SALES' 
   AND tgt_prod.source_entity = 'SRC_SELF_SERVICE_SALES'
ON CONFLICT (sale_src_id, source_system, source_entity) DO NOTHING;

INSERT INTO bl_3nf.ce_sales (sale_src_id, station_id, employee_id, payment_id, client_id, product_id, sale_dt, amount, discount_amount, product_cost, total, insert_dt, update_dt, source_system, source_entity)
SELECT COALESCE(src.sale_id, 'n.a.'), COALESCE(tgt_stat.station_id, -1), COALESCE(tgt_emp.employee_id, -1), 
       COALESCE(tgt_pay.payment_id, -1), COALESCE(tgt_cli.client_id, -1), COALESCE(tgt_prod.product_id, -1), 
       COALESCE((src.sale_date_time::TIMESTAMP)::DATE, '1900-01-01'::DATE), COALESCE(REPLACE(src.amount, ',', '.')::NUMERIC(10,2), 0), COALESCE(REPLACE(src.discount_amount, ',', '.')::NUMERIC(10,2), 0), 
       COALESCE(REPLACE(src.product_cost, ',', '.')::NUMERIC(10,2), 0), COALESCE(REPLACE(src.total, ',', '.')::NUMERIC(10,2), 0), CURRENT_DATE, CURRENT_DATE, 
       'SA_STANDARD_SALES', 'SRC_STANDARD_SALES'
FROM sa_standard_sales.src_standard_sales src
LEFT JOIN bl_3nf.ce_stations tgt_stat ON (src.station_code || src.state) = tgt_stat.station_src_id 
   AND tgt_stat.source_system = 'SA_STANDARD_SALES' 
   AND tgt_stat.source_entity = 'SRC_STANDARD_SALES'
LEFT JOIN bl_3nf.ce_employees_scd tgt_emp ON src.employee_doc_id = tgt_emp.employee_src_id 
   AND tgt_emp.source_system = 'SA_STANDARD_SALES' 
   AND tgt_emp.source_entity = 'SRC_STANDARD_SALES' 
   AND tgt_emp.is_active = 'Y'
LEFT JOIN bl_3nf.ce_payments tgt_pay ON src.form_of_payment = tgt_pay.payment_src_id 
   AND tgt_pay.source_system = 'SA_STANDARD_SALES' 
   AND tgt_pay.source_entity = 'SRC_STANDARD_SALES'
LEFT JOIN bl_3nf.ce_clients tgt_cli ON src.client_doc_id = tgt_cli.client_src_id 
   AND tgt_cli.source_system = 'SA_STANDARD_SALES' 
   AND tgt_cli.source_entity = 'SRC_STANDARD_SALES'
LEFT JOIN bl_3nf.ce_products tgt_prod ON src.product = tgt_prod.product_src_id 
   AND tgt_prod.source_system = 'SA_STANDARD_SALES' 
   AND tgt_prod.source_entity = 'SRC_STANDARD_SALES'
ON CONFLICT (sale_src_id, source_system, source_entity) DO NOTHING;

COMMIT;