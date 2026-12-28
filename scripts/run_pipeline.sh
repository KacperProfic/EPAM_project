#!/usr/bin/env bash
# Create the warehouse, run the ETL twice (to prove it is repeatable) and run the tests.
# Connection comes from the standard PGHOST / PGPORT / PGUSER / PGPASSWORD / PGDATABASE variables.
set -euo pipefail
cd "$(dirname "$0")/.."
run() { psql -X -q -v ON_ERROR_STOP=1 "$@"; }
export PGOPTIONS="-c client_min_messages=warning"

for file in sql/*.sql; do run -f "$file"; done

unset PGOPTIONS
for attempt in 1 2; do
    echo "ETL run $attempt"
    PGOPTIONS="-c client_min_messages=warning" run -c "CALL bl_cl.proc_run_etl();"
    run -f tests/dq_checks.sql
done
run -f tests/incremental_test.sql
