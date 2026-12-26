#!/usr/bin/env bash
# Restores the backup into a separate database and checks that it is readable
set -euo pipefail
cd "$(dirname "$0")/.."
test_db=comp_reserving_restore_test
db() { docker compose exec -T db "$@"; }

db dropdb -U student --if-exists "$test_db"
db createdb -U student "$test_db"
trap 'db dropdb -U student "$test_db"' EXIT

db pg_restore -U student -d "$test_db" --exit-on-error < backup/comp_reserving.dump
db psql -U student -d "$test_db" -v ON_ERROR_STOP=1 -c "
  SELECT (SELECT COUNT(*) FROM computers) AS computers,
         (SELECT COUNT(*) FROM customers) AS customers,
         (SELECT COUNT(*) FROM bookings)  AS bookings,
         (SELECT COUNT(*) FROM payments)  AS payments"
echo "Restore test passed"
