-- Users and permissions. The final ROLLBACK removes the demo roles.
-- Three "permission denied" errors in the output are expected.
BEGIN;

-- Group roles hold the permissions; NOLOGIN means nobody connects as the group itself
CREATE ROLE club_analyst NOLOGIN;
CREATE ROLE club_manager NOLOGIN;

-- The analyst only reads, and has no access to customers (personal data)
GRANT SELECT ON clubs, zones, computers, bookings, payments TO club_analyst;

-- The manager works with customers, bookings and payments
GRANT SELECT ON ALL TABLES IN SCHEMA public TO club_manager;
GRANT INSERT ON customers, bookings, payments TO club_manager;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO club_manager;
-- Only this column: a manager can cancel a booking but not change its price
GRANT UPDATE (status) ON bookings TO club_manager;

-- Real users receive permissions through a group.
-- They have no password here; a real one is set with \password anna
CREATE ROLE anna LOGIN IN ROLE club_manager;
CREATE ROLE oleg LOGIN IN ROLE club_analyst;

\echo '--- oleg (analyst) can read revenue'
SET LOCAL ROLE oleg;
SELECT SUM(amount) AS revenue FROM payments;

\echo '--- ...but cannot see customers'
SAVEPOINT s;
SELECT * FROM customers;
ROLLBACK TO SAVEPOINT s;

\echo '--- anna (manager) can cancel a booking'
SET LOCAL ROLE anna;
UPDATE bookings SET status = 'cancelled' WHERE id = 3 RETURNING id, status;

\echo '--- ...but cannot change its price'
SAVEPOINT s;
UPDATE bookings SET total_price = 1 WHERE id = 3;
ROLLBACK TO SAVEPOINT s;

\echo '--- REVOKE: managers can no longer add payments'
RESET ROLE;
REVOKE INSERT ON payments FROM club_manager;
SET LOCAL ROLE anna;
SAVEPOINT s;
INSERT INTO payments (booking_id, amount, method) VALUES (4, 480, 'cash');
ROLLBACK TO SAVEPOINT s;

RESET ROLE;
ROLLBACK;
