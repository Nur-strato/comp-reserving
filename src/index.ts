import path from 'node:path';
import express, { NextFunction, Request, Response } from 'express';
import { PoolClient } from 'pg';
import { pool, transaction } from './db';

class HttpError extends Error {
  constructor(readonly status: number, message: string) {
    super(message);
  }
}

const app = express();
app.use(express.json());
app.use(express.static(path.join(__dirname, '../public')));

app.get('/api/clubs', async (_req, res) => {
  const { rows } = await pool.query('SELECT id, name, address FROM clubs ORDER BY name');
  res.json(rows);
});

// All computers of a club, each marked free or busy for the chosen time
app.get('/api/clubs/:id/computers', async (req, res) => {
  const { from, to } = req.query;
  if (!from || !to) throw new HttpError(400, 'Choose a date and time');
  const { rows } = await pool.query(
    `SELECT c.id, c.number, z.name AS zone, z.price_per_hour,
            NOT EXISTS (
              SELECT 1 FROM bookings b
              WHERE b.computer_id = c.id AND b.status = 'active'
                AND tstzrange(b.starts_at, b.ends_at) && tstzrange($2, $3)
            ) AS is_free
     FROM computers c
     JOIN zones z ON z.id = c.zone_id
     WHERE z.club_id = $1
     ORDER BY z.price_per_hour, z.id, c.number`,
    [req.params.id, from, to],
  );
  res.json(rows);
});

app.get('/api/bookings', async (_req, res) => {
  const { rows } = await pool.query(
    'SELECT * FROM booking_details ORDER BY starts_at DESC LIMIT 100',
  );
  res.json(rows);
});

app.post('/api/bookings', async (req, res) => {
  const { computerId, fullName, phone, from, to } = req.body ?? {};
  if (!computerId || !fullName || !phone || !from || !to) {
    throw new HttpError(400, 'Fill in all fields');
  }
  if (!(new Date(from) > new Date())) {
    throw new HttpError(400, 'Booking must start in the future');
  }

  const booking = await transaction(async (client) => {
    // A known phone number means a returning customer
    const customer = await client.query(
      `INSERT INTO customers (full_name, phone) VALUES (TRIM($1), $2)
       ON CONFLICT (phone) DO UPDATE SET phone = EXCLUDED.phone
       RETURNING id`,
      [fullName, phone],
    );
    const { rows } = await client.query(
      `INSERT INTO bookings (computer_id, customer_id, starts_at, ends_at)
       VALUES ($1, $2, $3, $4) RETURNING id, total_price`,
      [computerId, customer.rows[0].id, from, to],
    );
    return rows[0];
  });
  res.status(201).json(booking);
});

// Locks the booking row so that paying and cancelling cannot happen at the same time
async function lockUnpaidBooking(client: PoolClient, id: string) {
  const { rows } = await client.query('SELECT status FROM bookings WHERE id = $1 FOR UPDATE', [id]);
  if (!rows[0]) throw new HttpError(404, 'Booking not found');
  if (rows[0].status !== 'active') throw new HttpError(409, 'Booking is cancelled');
  const payment = await client.query('SELECT 1 FROM payments WHERE booking_id = $1', [id]);
  if (payment.rowCount) throw new HttpError(409, 'Booking is already paid');
}

app.post('/api/bookings/:id/cancel', async (req, res) => {
  await transaction(async (client) => {
    await lockUnpaidBooking(client, req.params.id);
    await client.query(`UPDATE bookings SET status = 'cancelled' WHERE id = $1`, [req.params.id]);
  });
  res.sendStatus(204);
});

app.post('/api/bookings/:id/pay', async (req, res) => {
  await transaction(async (client) => {
    await lockUnpaidBooking(client, req.params.id);
    await client.query(
      `INSERT INTO payments (booking_id, amount, method)
       SELECT id, total_price, $2 FROM bookings WHERE id = $1`,
      [req.params.id, req.body?.method ?? 'cash'],
    );
  });
  res.sendStatus(204);
});

// PostgreSQL error codes that mean the request was wrong, not the server
const dbErrors: Record<string, [number, string]> = {
  '23P01': [409, 'This computer is already booked for that time'],
  '23514': [400, 'Check the phone (+996...), duration (1-12 hours) and payment method'],
  '23502': [404, 'Computer not found'], // the trigger found no price for it
  '22P02': [400, 'Invalid value'],
  '22003': [400, 'Invalid value'],
  '22007': [400, 'Invalid date'],
  '22008': [400, 'Invalid date'],
  '22001': [400, 'Value is too long'],
  '22000': [400, 'End time must be after start time'],
};

app.use((error: any, _req: Request, res: Response, _next: NextFunction) => {
  const known = dbErrors[error.code];
  if (known) return res.status(known[0]).json({ error: known[1] });
  const status = error.status ?? 500;
  if (status >= 500) console.error(error);
  res.status(status).json({ error: status >= 500 ? 'Server error' : error.message });
});

const port = Number(process.env.PORT ?? 3000);
app.listen(port, '127.0.0.1', () => console.log(`http://localhost:${port}`));
