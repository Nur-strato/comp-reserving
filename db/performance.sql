-- Compares queries without and with indexes on about 48,000 temporary bookings.
-- Everything is rolled back at the end. Do not run it while the site is in use:
-- the bookings table stays locked until the script finishes.
BEGIN;

INSERT INTO customers (full_name, phone)
SELECT 'Load Test ' || n, '+99611' || LPAD(n::text, 7, '0')
FROM generate_series(1, 2000) AS n;

INSERT INTO bookings (computer_id, customer_id, starts_at, ends_at)
SELECT c.id,
       (SELECT MIN(id) FROM customers WHERE full_name LIKE 'Load Test %') + (n * 24 + c.id) % 2000,
       TIMESTAMPTZ '2020-01-01' + n * INTERVAL '2 hours',
       TIMESTAMPTZ '2020-01-01' + n * INTERVAL '2 hours' + INTERVAL '1 hour'
FROM computers c CROSS JOIN generate_series(1, 2000) AS n;

DROP INDEX bookings_customer_idx, bookings_starts_at_idx;
ANALYZE customers, bookings;

\echo '=== WITHOUT INDEXES: bookings of one customer'
EXPLAIN ANALYZE SELECT * FROM bookings
WHERE customer_id = (SELECT id FROM customers WHERE phone = '+996110000100');
\echo '=== WITHOUT INDEXES: bookings of one day'
EXPLAIN ANALYZE SELECT * FROM bookings
WHERE starts_at >= '2020-03-01' AND starts_at < '2020-03-02';

CREATE INDEX bookings_customer_idx ON bookings (customer_id);
CREATE INDEX bookings_starts_at_idx ON bookings (starts_at);

\echo '=== WITH INDEXES: bookings of one customer'
EXPLAIN ANALYZE SELECT * FROM bookings
WHERE customer_id = (SELECT id FROM customers WHERE phone = '+996110000100');
\echo '=== WITH INDEXES: bookings of one day'
EXPLAIN ANALYZE SELECT * FROM bookings
WHERE starts_at >= '2020-03-01' AND starts_at < '2020-03-02';

ROLLBACK;
-- Remove the space left by the rolled back rows
VACUUM ANALYZE customers, bookings;
