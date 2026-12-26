-- Uses a separate demo customer, who is removed at the end.

\echo '--- 1. COMMIT: the booking and its payment are saved together'
BEGIN;
INSERT INTO customers (full_name, phone) VALUES ('Transaction Demo', '+996000000050');
INSERT INTO bookings (computer_id, customer_id, starts_at, ends_at)
SELECT 5, id, date_trunc('day', now()) + INTERVAL '30 days 10 hours',
              date_trunc('day', now()) + INTERVAL '30 days 12 hours'
FROM customers WHERE phone = '+996000000050';
INSERT INTO payments (booking_id, amount, method)
SELECT id, total_price, 'card' FROM booking_details WHERE phone = '+996000000050';
COMMIT;
SELECT computer, total_price, is_paid FROM booking_details WHERE phone = '+996000000050';

\echo '--- 2. ROLLBACK: the change disappears'
BEGIN;
UPDATE zones SET price_per_hour = 1 WHERE id = 1;
SELECT price_per_hour AS inside_transaction FROM zones WHERE id = 1;
ROLLBACK;
SELECT price_per_hour AS after_rollback FROM zones WHERE id = 1;

\echo '--- 3. SAVEPOINT: computer 5 is taken (the error is expected), so book computer 6'
BEGIN;
SAVEPOINT before_booking;
INSERT INTO bookings (computer_id, customer_id, starts_at, ends_at)
SELECT 5, id, date_trunc('day', now()) + INTERVAL '30 days 11 hours',
              date_trunc('day', now()) + INTERVAL '30 days 13 hours'
FROM customers WHERE phone = '+996000000050';
ROLLBACK TO SAVEPOINT before_booking;
INSERT INTO bookings (computer_id, customer_id, starts_at, ends_at)
SELECT 6, id, date_trunc('day', now()) + INTERVAL '30 days 11 hours',
              date_trunc('day', now()) + INTERVAL '30 days 13 hours'
FROM customers WHERE phone = '+996000000050';
COMMIT;
SELECT computer, status, is_paid FROM booking_details WHERE phone = '+996000000050' ORDER BY computer;

\echo '--- 4. FOR UPDATE: lock a booking so nobody can pay for it while it is cancelled'
BEGIN;
SELECT b.id IS NOT NULL AS locked, b.status
FROM bookings b JOIN customers cu ON cu.id = b.customer_id
WHERE cu.phone = '+996000000050' AND b.computer_id = 6
FOR UPDATE OF b;
UPDATE bookings SET status = 'cancelled'
WHERE computer_id = 6
  AND customer_id = (SELECT id FROM customers WHERE phone = '+996000000050');
COMMIT;

\echo '--- 5. Isolation level: every query here sees the same snapshot of the data'
BEGIN ISOLATION LEVEL REPEATABLE READ;
SHOW transaction_isolation;
SELECT COUNT(*) AS payments, SUM(amount) AS revenue FROM payments;
COMMIT;

\echo '--- Cleanup'
BEGIN;
DELETE FROM payments WHERE booking_id IN (SELECT id FROM booking_details WHERE phone = '+996000000050');
DELETE FROM bookings WHERE customer_id = (SELECT id FROM customers WHERE phone = '+996000000050');
DELETE FROM customers WHERE phone = '+996000000050';
COMMIT;
