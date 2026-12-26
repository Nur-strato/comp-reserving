-- INSERT, UPDATE and DELETE. The final ROLLBACK keeps the demo data unchanged.
BEGIN;

INSERT INTO customers (full_name, phone)
VALUES ('David Black', '+996000000040')
RETURNING id, full_name;

UPDATE customers SET full_name = 'David Gray'
WHERE phone = '+996000000040'
RETURNING id, full_name;

-- Raise all VIP prices by 10%. Existing bookings keep their old total_price.
UPDATE zones SET price_per_hour = price_per_hour * 1.10
WHERE name = 'VIP'
RETURNING name, price_per_hour;

-- Upsert: the phone already exists, so the name is updated instead
INSERT INTO customers (full_name, phone)
VALUES ('David White', '+996000000040')
ON CONFLICT (phone) DO UPDATE SET full_name = EXCLUDED.full_name
RETURNING id, full_name;

DELETE FROM customers
WHERE phone = '+996000000040'
RETURNING id, full_name;

ROLLBACK;
