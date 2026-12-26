# Computer Reservation

Final project for the Database course: a small system for booking computers in gaming clubs.

**Stack:** PostgreSQL 16, Node.js + TypeScript (Express, `pg`), plain HTML/CSS/JS.
All queries are written in SQL by hand, without an ORM.

## Run

Requires Node.js 22.9+ and Docker.

```bash
npm install
docker compose up -d --wait   # creates the tables and demo data
npm run build
npm start                     # http://localhost:3000
```

The defaults work without configuration; to change them, copy `.env.example` to `.env`.
To reset the database: `docker compose down -v`, then start it again.

## Database

```mermaid
erDiagram
    clubs ||--o{ zones : "is divided into"
    zones ||--o{ computers : contains
    computers ||--o{ bookings : "is reserved in"
    customers ||--o{ bookings : makes
    bookings ||--o| payments : "is paid by"

    clubs { int id PK
            varchar name UK
            varchar address }
    zones { int id PK
            int club_id FK
            varchar name
            numeric price_per_hour }
    computers { int id PK
                int zone_id FK
                int number }
    customers { int id PK
                varchar full_name
                varchar phone UK }
    bookings { int id PK
               int computer_id FK
               int customer_id FK
               timestamptz starts_at
               timestamptz ends_at
               varchar status
               numeric total_price
               timestamptz created_at }
    payments { int id PK
               int booking_id FK "unique"
               numeric amount
               varchar method
               timestamptz paid_at }
```

- **Normalization (3NF).** The price belongs to the zone, not to every computer; customer
  data is stored once. `bookings.total_price` is a deliberate snapshot of the price at the
  moment of booking.
- **No double booking.** An `EXCLUDE` constraint forbids overlapping active bookings of one
  computer, even when two requests arrive at the same time.
- **Trigger** calculates the booking price inside the database.
- **View** `booking_details` joins all tables for the bookings list.
- **Transactions** with row locking are used to book, pay and cancel.
- **Indexes** on the booking's customer and start time, plus those created by constraints.

| File | Contents |
| --- | --- |
| `db/01_schema.sql` | tables, constraints, indexes, trigger, view |
| `db/02_seed.sql` | fictional demo data |
| `db/queries.sql` | example queries: joins, grouping, window function |

## Limitations

This is a study project: there is no login, and payment only records a row in the database.
