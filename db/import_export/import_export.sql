-- CSV files are loaded into temporary tables first, then moved to the real ones.
-- Rows that already exist are skipped, so the script can be run again.
-- Paths are relative: without Docker, run it from the project folder.
BEGIN;

CREATE TEMP TABLE import_customers (full_name TEXT, phone TEXT) ON COMMIT DROP;
\copy import_customers FROM 'db/import_export/new_customers.csv' WITH (FORMAT csv, HEADER)
INSERT INTO customers (full_name, phone)
SELECT full_name, phone FROM import_customers
ON CONFLICT (phone) DO NOTHING;

-- The file contains names, so JOIN finds the matching zone id
CREATE TEMP TABLE import_computers (club TEXT, zone TEXT, number INT) ON COMMIT DROP;
\copy import_computers FROM 'db/import_export/new_computers.csv' WITH (FORMAT csv, HEADER)
INSERT INTO computers (zone_id, number)
SELECT z.id, i.number
FROM import_computers i
JOIN clubs cl ON cl.name = i.club
JOIN zones z  ON z.club_id = cl.id AND z.name = i.zone
ON CONFLICT (zone_id, number) DO NOTHING;

COMMIT;

-- Export a report to the current folder (with Docker: / inside the container)
\copy (SELECT id, club, zone, computer, starts_at, status, total_price, is_paid FROM booking_details ORDER BY id) TO 'bookings_report.csv' WITH (FORMAT csv, HEADER)
