CREATE EXTENSION IF NOT EXISTS file_fdw; 

CREATE SERVER pglog FOREIGN DATA WRAPPER file_fdw; 

CREATE SCHEMA IF NOT EXISTS sa_self_service_sales;  

CREATE SCHEMA IF NOT EXISTS sa_standard_sales; 

CREATE FOREIGN TABLE sa_self_service_sales.ext_self_service_sales (  
sale_id VARCHAR(4000),  
station_code VARCHAR(4000),  
state VARCHAR(4000),  
city VARCHAR(4000),  
capital VARCHAR(4000),  
order_id VARCHAR(4000),  
product VARCHAR(4000),  
subcategory VARCHAR(4000),  
category VARCHAR(4000),  
client_doc_id VARCHAR(4000),  
client VARCHAR(4000),  
sale_date_time VARCHAR(4000),  
product_cost VARCHAR(4000),  
discount_amount VARCHAR(4000),  
amount VARCHAR(4000),  
total VARCHAR(4000),  
form_of_payment VARCHAR(4000)  
)  
SERVER pglog  
OPTIONS (filename 'C:/data/src_self_service_sales.csv', format 'csv', header 'true');  

CREATE FOREIGN TABLE sa_standard_sales.ext_standard_sales (  
sale_id VARCHAR(4000),  
station_code VARCHAR(4000),  
state VARCHAR(4000),  
city VARCHAR(4000),  
capital VARCHAR(4000),  
order_id VARCHAR(4000),  
employee_doc_id VARCHAR(4000),  
employee VARCHAR(4000),  
product VARCHAR(4000),  
subcategory VARCHAR(4000),  
category VARCHAR(4000),  
client_doc_id VARCHAR(4000),  
client VARCHAR(4000),  
sale_date_time VARCHAR(4000),  
product_cost VARCHAR(4000),  
discount_amount VARCHAR(4000),  
amount VARCHAR(4000),  
total VARCHAR(4000),  
form_of_payment VARCHAR(4000)  
)  
SERVER pglog  
OPTIONS (filename 'C:/data/src_standard_sales.csv', format 'csv', header 'true'); 

DROP TABLE IF EXISTS sa_self_service_sales.src_self_service_sales;
CREATE TABLE sa_self_service_sales.src_self_service_sales (  
sale_id VARCHAR(4000),  
station_code VARCHAR(4000),  
state VARCHAR(4000),  
city VARCHAR(4000),  
capital VARCHAR(4000),  
order_id VARCHAR(4000),  
product VARCHAR(4000),  
subcategory VARCHAR(4000),  
category VARCHAR(4000),  
client_doc_id VARCHAR(4000),  
client VARCHAR(4000),  
sale_date_time VARCHAR(4000),  
product_cost VARCHAR(4000),  
discount_amount VARCHAR(4000),  
amount VARCHAR(4000),  
total VARCHAR(4000),  
form_of_payment VARCHAR(4000),  
insert_dt VARCHAR(4000) NOT NULL DEFAULT TO_CHAR(CURRENT_DATE, 'YYYY-MM-DD'),  
source_system VARCHAR(100) NOT NULL DEFAULT 'SELF_SERVICE_SYSTEM',  
source_entity VARCHAR(100) NOT NULL DEFAULT 'EXT_SELF_SERVICE_SALES'  
);  

DROP TABLE IF EXISTS sa_standard_sales.src_standard_sales;
CREATE TABLE sa_standard_sales.src_standard_sales (  
sale_id VARCHAR(4000),  
station_code VARCHAR(4000),  
state VARCHAR(4000),  
city VARCHAR(4000),  
capital VARCHAR(4000),  
order_id VARCHAR(4000),  
employee_doc_id VARCHAR(4000),  
employee VARCHAR(4000),  
product VARCHAR(4000),  
subcategory VARCHAR(4000),  
category VARCHAR(4000),  
client_doc_id VARCHAR(4000),  
client VARCHAR(4000),  
sale_date_time VARCHAR(4000),  
product_cost VARCHAR(4000),  
discount_amount VARCHAR(4000),  
amount VARCHAR(4000),  
total VARCHAR(4000),  
form_of_payment VARCHAR(4000),  
insert_dt VARCHAR(4000) NOT NULL DEFAULT TO_CHAR(CURRENT_DATE, 'YYYY-MM-DD'),  
source_system VARCHAR(100) NOT NULL DEFAULT 'STANDARD_SYSTEM',  
source_entity VARCHAR(100) NOT NULL DEFAULT 'EXT_STANDARD_SALES'  
);

INSERT INTO sa_self_service_sales.src_self_service_sales (
    sale_id, station_code, state, city, capital, order_id, product, subcategory, category,
    client_doc_id, client, sale_date_time, product_cost, discount_amount, amount, total, form_of_payment
)
SELECT DISTINCT
    sale_id, station_code, state, city, capital, order_id, product, subcategory, category,
    client_doc_id, client, sale_date_time, product_cost, discount_amount, amount, total, form_of_payment
FROM sa_self_service_sales.ext_self_service_sales
ON CONFLICT DO NOTHING;

INSERT INTO sa_standard_sales.src_standard_sales (
    sale_id, station_code, state, city, capital, order_id, employee_doc_id, employee, product,
    subcategory, category, client_doc_id, client, sale_date_time, product_cost, discount_amount,
    amount, total, form_of_payment
)
SELECT DISTINCT
    sale_id, station_code, state, city, capital, order_id, employee_doc_id, employee, product,
    subcategory, category, client_doc_id, client, sale_date_time, product_cost, discount_amount,
    amount, total, form_of_payment
FROM sa_standard_sales.ext_standard_sales
ON CONFLICT DO NOTHING;

COMMIT;