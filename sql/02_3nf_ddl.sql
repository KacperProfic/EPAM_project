-- 3NF layer: tables and default (-1) rows. Data is loaded by the bl_cl procedures.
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
    CONSTRAINT pk_ce_employees_scd PRIMARY KEY (employee_id),
    CONSTRAINT uniq_ce_employees_scd_src UNIQUE (employee_src_id, start_dt)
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
