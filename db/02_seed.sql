-- Fictional demo data
INSERT INTO clubs (name, address) VALUES
    ('Pixel Room', '10 Example Street'),
    ('Night Shift', '25 Sample Avenue');

INSERT INTO zones (club_id, name, price_per_hour) VALUES
    (1, 'Standard', 80), (1, 'VIP', 150),
    (2, 'Standard', 70), (2, 'Bootcamp', 120);

-- Six computers in every zone
INSERT INTO computers (zone_id, number)
SELECT z.id, n FROM zones z CROSS JOIN generate_series(1, 6) AS n
ORDER BY z.id, n;

INSERT INTO customers (full_name, phone) VALUES
    ('Alice Brown', '+996000000001'),
    ('Bob Green',   '+996000000002'),
    ('Carol White', '+996000000003');

-- total_price is filled in by the trigger
INSERT INTO bookings (computer_id, customer_id, starts_at, ends_at)
SELECT v.computer_id, v.customer_id,
       date_trunc('day', now()) + v.start_offset,
       date_trunc('day', now()) + v.start_offset + v.duration
FROM (VALUES
    (1,  1, INTERVAL '-2 days 6 hours',  INTERVAL '2 hours'),
    (8,  2, INTERVAL '-1 day 9 hours',   INTERVAL '3 hours'),
    (14, 3, INTERVAL '1 day 12 hours',   INTERVAL '2 hours'),
    (20, 1, INTERVAL '1 day 15 hours',   INTERVAL '4 hours')
) AS v (computer_id, customer_id, start_offset, duration);

INSERT INTO payments (booking_id, amount, method)
SELECT id, total_price, 'cash' FROM bookings WHERE id IN (1, 2);
