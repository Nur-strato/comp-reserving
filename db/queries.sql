-- Example queries for the project defence

-- 1. Free computers of club 1 for the next two hours
SELECT z.name AS zone, c.number, z.price_per_hour
FROM computers c
JOIN zones z ON z.id = c.zone_id
WHERE z.club_id = 1
  AND NOT EXISTS (
      SELECT 1 FROM bookings b
      WHERE b.computer_id = c.id AND b.status = 'active'
        AND tstzrange(b.starts_at, b.ends_at) && tstzrange(now(), now() + INTERVAL '2 hours')
  )
ORDER BY z.name, c.number;

-- 2. Revenue and number of paid bookings per club (clubs with no payments included)
SELECT cl.name, COUNT(p.id) AS paid_bookings, COALESCE(SUM(p.amount), 0) AS revenue
FROM clubs cl
LEFT JOIN zones z     ON z.club_id = cl.id
LEFT JOIN computers c ON c.zone_id = z.id
LEFT JOIN bookings b  ON b.computer_id = c.id
LEFT JOIN payments p  ON p.booking_id = b.id
GROUP BY cl.id, cl.name
ORDER BY revenue DESC;

-- 3. Customers with more than one active booking
SELECT cu.full_name, COUNT(*) AS bookings, SUM(b.total_price) AS total
FROM customers cu
JOIN bookings b ON b.customer_id = cu.id AND b.status = 'active'
GROUP BY cu.id, cu.full_name
HAVING COUNT(*) > 1;

-- 4. Customers ranked by booked amount (window function)
SELECT full_name, total, RANK() OVER (ORDER BY total DESC) AS place
FROM (
    SELECT cu.full_name, SUM(b.total_price) AS total
    FROM customers cu
    JOIN bookings b ON b.customer_id = cu.id AND b.status = 'active'
    GROUP BY cu.id, cu.full_name
) t;

-- 5. Unpaid active bookings, using the view
SELECT id, club, zone, computer, customer, total_price
FROM booking_details
WHERE status = 'active' AND NOT is_paid;
