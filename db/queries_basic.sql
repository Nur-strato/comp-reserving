-- 1. Zones from the cheapest to the most expensive
SELECT name, price_per_hour FROM zones ORDER BY price_per_hour;

-- 2. Zones within a price range
SELECT name, price_per_hour FROM zones WHERE price_per_hour BETWEEN 75 AND 130;

-- 3. Search customers by part of the name, ignoring case
SELECT full_name, phone FROM customers WHERE full_name ILIKE '%br%';

-- 4. The three latest active bookings
SELECT id, computer_id, starts_at, total_price
FROM bookings
WHERE status = 'active'
ORDER BY starts_at DESC
LIMIT 3;

-- 5. Zones together with their clubs (INNER JOIN)
SELECT cl.name AS club, z.name AS zone, z.price_per_hour
FROM zones z
JOIN clubs cl ON cl.id = z.club_id
ORDER BY cl.name, z.name;

-- 6. Number of computers in each club
SELECT cl.name AS club, COUNT(c.id) AS computers
FROM clubs cl
LEFT JOIN zones z     ON z.club_id = cl.id
LEFT JOIN computers c ON c.zone_id = z.id
GROUP BY cl.id, cl.name;

-- 7. Computers that were never booked (LEFT JOIN + IS NULL)
SELECT c.id, c.number
FROM computers c
LEFT JOIN bookings b ON b.computer_id = c.id
WHERE b.id IS NULL
ORDER BY c.id;
