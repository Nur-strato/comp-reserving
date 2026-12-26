-- Document-style (NoSQL) data inside PostgreSQL, using JSONB.
-- The final ROLLBACK removes the demo table.
BEGIN;

-- Each document may have different fields, without changing the table
CREATE TABLE computer_specs (
    computer_id INT PRIMARY KEY REFERENCES computers (id),
    specs       JSONB NOT NULL
);

INSERT INTO computer_specs VALUES
    (1, '{"cpu": "Demo CPU 5", "ram_gb": 16}'),
    (7, '{"cpu": "Demo CPU 9", "ram_gb": 32, "monitor": {"hz": 240}, "extras": ["headset", "webcam"]}'),
    (8, '{"cpu": "Demo CPU 9", "ram_gb": 32, "extras": ["headset"]}');

-- Read fields, including a nested one (NULL when the document does not have it)
SELECT computer_id, specs ->> 'cpu' AS cpu, specs -> 'monitor' ->> 'hz' AS hz
FROM computer_specs
ORDER BY computer_id;

-- Find documents that contain the given part
SELECT computer_id FROM computer_specs WHERE specs @> '{"extras": ["headset"]}';

-- Change one field of one document
UPDATE computer_specs SET specs = specs || '{"ram_gb": 64}'
WHERE computer_id = 1
RETURNING computer_id, specs;

-- This index type speeds up searches with @>
CREATE INDEX computer_specs_idx ON computer_specs USING gin (specs);

-- Documents can still be joined with ordinary tables
SELECT z.name AS zone, c.number, s.specs ->> 'ram_gb' AS ram_gb
FROM computer_specs s
JOIN computers c ON c.id = s.computer_id
JOIN zones z     ON z.id = c.zone_id
ORDER BY c.id;

ROLLBACK;
