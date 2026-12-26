-- The same tables joined in different ways

-- INNER JOIN: only bookings that have a payment
SELECT b.id AS booking, p.amount
FROM bookings b
INNER JOIN payments p ON p.booking_id = b.id;

-- LEFT JOIN: all bookings; amount is NULL when there is no payment
SELECT b.id AS booking, p.amount
FROM bookings b
LEFT JOIN payments p ON p.booking_id = b.id
ORDER BY b.id;

-- RIGHT JOIN: the same result as above with the tables swapped
SELECT b.id AS booking, p.amount
FROM payments p
RIGHT JOIN bookings b ON p.booking_id = b.id
ORDER BY b.id;

-- FULL JOIN: compare the zones of two clubs, keeping zones that only one of them has
SELECT a.name AS pixel_room, b.name AS night_shift
FROM (SELECT name FROM zones WHERE club_id = 1) a
FULL JOIN (SELECT name FROM zones WHERE club_id = 2) b ON a.name = b.name;

-- CROSS JOIN: every club with every payment method
SELECT cl.name, m.method
FROM clubs cl
CROSS JOIN (VALUES ('cash'), ('card')) AS m (method)
ORDER BY cl.name, m.method;

-- SELF JOIN: pairs of zones in the same club with their price difference
SELECT a.name AS cheaper, b.name AS more_expensive,
       b.price_per_hour - a.price_per_hour AS difference
FROM zones a
JOIN zones b ON b.club_id = a.club_id AND b.price_per_hour > a.price_per_hour;
