-- Lets a GiST index compare plain integers (used by the no-overlap rule)
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE clubs (
    id      SERIAL PRIMARY KEY,
    name    VARCHAR(100) NOT NULL UNIQUE,
    address VARCHAR(200) NOT NULL
);

-- A club is divided into zones, and the price depends on the zone
CREATE TABLE zones (
    id             SERIAL PRIMARY KEY,
    club_id        INT NOT NULL REFERENCES clubs (id) ON DELETE CASCADE,
    name           VARCHAR(50) NOT NULL,
    price_per_hour NUMERIC(8, 2) NOT NULL CHECK (price_per_hour > 0),
    UNIQUE (club_id, name)
);

CREATE TABLE computers (
    id      SERIAL PRIMARY KEY,
    zone_id INT NOT NULL REFERENCES zones (id) ON DELETE CASCADE,
    number  INT NOT NULL CHECK (number > 0),
    UNIQUE (zone_id, number)
);

CREATE TABLE customers (
    id        SERIAL PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL CHECK (full_name <> ''),
    phone     VARCHAR(16) NOT NULL UNIQUE CHECK (phone ~ '^\+[0-9]{9,15}$')
);

CREATE TABLE bookings (
    id          SERIAL PRIMARY KEY,
    computer_id INT NOT NULL REFERENCES computers (id),
    customer_id INT NOT NULL REFERENCES customers (id),
    starts_at   TIMESTAMPTZ NOT NULL,
    ends_at     TIMESTAMPTZ NOT NULL,
    status      VARCHAR(10) NOT NULL DEFAULT 'active'
                CHECK (status IN ('active', 'cancelled')),
    -- Price at the moment of booking: later zone price changes must not affect it
    total_price NUMERIC(10, 2) NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (ends_at >= starts_at + INTERVAL '1 hour'
       AND ends_at <= starts_at + INTERVAL '12 hours'),
    -- Two active bookings of one computer can never overlap
    CONSTRAINT bookings_no_overlap EXCLUDE USING gist (
        computer_id WITH =,
        tstzrange(starts_at, ends_at) WITH &&
    ) WHERE (status = 'active')
);

CREATE INDEX bookings_customer_idx ON bookings (customer_id);
CREATE INDEX bookings_starts_at_idx ON bookings (starts_at);

-- One booking has at most one payment
CREATE TABLE payments (
    id         SERIAL PRIMARY KEY,
    booking_id INT NOT NULL UNIQUE REFERENCES bookings (id),
    amount     NUMERIC(10, 2) NOT NULL CHECK (amount > 0),
    method     VARCHAR(10) NOT NULL CHECK (method IN ('cash', 'card')),
    paid_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- The database calculates the price itself, so the client cannot fake it
CREATE FUNCTION set_booking_price() RETURNS TRIGGER AS $$
BEGIN
    SELECT ROUND(z.price_per_hour * EXTRACT(EPOCH FROM NEW.ends_at - NEW.starts_at) / 3600, 2)
    INTO NEW.total_price
    FROM computers c
    JOIN zones z ON z.id = c.zone_id
    WHERE c.id = NEW.computer_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER bookings_set_price
    BEFORE INSERT ON bookings
    FOR EACH ROW EXECUTE FUNCTION set_booking_price();

CREATE VIEW booking_details AS
SELECT b.id, cl.name AS club, z.name AS zone, c.number AS computer,
       cu.full_name AS customer, cu.phone, b.starts_at, b.ends_at,
       b.status, b.total_price, p.id IS NOT NULL AS is_paid
FROM bookings b
JOIN computers c      ON c.id = b.computer_id
JOIN zones z          ON z.id = c.zone_id
JOIN clubs cl         ON cl.id = z.club_id
JOIN customers cu     ON cu.id = b.customer_id
LEFT JOIN payments p  ON p.booking_id = b.id;
