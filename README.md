# Gas Station Sales Data Warehouse

PostgreSQL data warehouse for a fictional Brazilian gas station network (RPEB), built as the final project of my Data Engineering internship at EPAM Systems. It integrates sales from two source systems, standard and self-service stations, into a star schema used by a Power BI report.

**Stack:** PostgreSQL 16, PL/pgSQL, Docker, Power BI (DAX), GitHub Actions

## Architecture

```mermaid
flowchart LR
    A[CSV files] -->|file_fdw| B[ext_* foreign tables]
    B --> C[src_* staging]
    C --> D[bl_3nf: normalized layer]
    D --> E[bl_dm: star schema]
    E --> F[Power BI]
```

| Layer | Schema | Purpose |
|---|---|---|
| Staging | `sa_standard_sales`, `sa_self_service_sales` | Source data as text, new rows appended |
| 3NF | `bl_3nf` | Typed, normalized entities with surrogate keys and source lineage |
| Data mart | `bl_dm` | 6 dimensions and `fct_sales_dd`, partitioned by month |
| Cleansing | `bl_cl` | Load procedures and the ETL log (`log_etl`) |

## Design decisions

- **Incremental and repeatable loads.** Only months with new or changed sales are rebuilt in the fact table. Running the ETL twice gives the same result.
- **SCD Type 2 for employees**, so past sales stay linked to the employee version valid at the time. Other dimensions use SCD Type 1 (overwrite).
- **Monthly range partitions** on the fact table, so a load replaces whole partitions and date filters can skip the others.
- **Joins on business key and source system.** The same key (for example the payment form `Cash`) exists in both sources; joining on the key alone would multiply facts.
- **Default `-1` dimension rows**, so a sale with a missing attribute is kept instead of being dropped.

## Run it

Requires Docker, Python 3 and `psql`. The original dataset is not included, so a script generates synthetic files with the same structure.

```bash
python3 scripts/generate_sample_data.py
```

```bash
docker compose up -d
```

```bash
PGHOST=localhost PGUSER=postgres PGPASSWORD=postgres ./scripts/run_pipeline.sh
```

`run_pipeline.sh` creates all objects, runs the ETL twice and runs the tests. GitHub Actions does the same on every push.

## Tests

- `tests/dq_checks.sql`: row counts and total sales match across staging, 3NF and the data mart; no unresolved dimensions; exactly one active version per employee.
- `tests/incremental_test.sql`: a second delivery adds exactly one fact, creates a new partition and a new SCD2 version.

## Repository structure

```
sql/           numbered scripts, executed in order
scripts/       sample data generator and pipeline runner
tests/         data quality and incremental load tests
dwh_design/    business requirements, logical and physical models
etl_pipeline/  notes on loading, partitioning and the PostgreSQL optimizer
dq_checks/     manual test documentation
power_bi/      Power BI report and its description
```

## Known limitations

- SCD2 versions start on the load date, because the source has no date of change. A second name change on the same day is not versioned.
- `unit_profit` is `total - product_cost`. If `product_cost` is a per-unit cost, as the source description says, it should be multiplied by `amount`.
