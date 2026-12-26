# Computer Reservation

Final project for the Database course: a small system for booking computers in gaming clubs.

**Author:** Nurmukhamed Abdumomun uulu · **ID:** 13080 · an13080@auca.kg

**Stack:** PostgreSQL 16, Node.js + TypeScript (Express, `pg`), plain HTML/CSS/JS.
All queries are written in SQL by hand, without an ORM.

![Booking page](screenshot.png)

## Run

### With Docker

Requires Node.js 22.9+ and Docker.

```bash
git clone https://github.com/Nur-strato/comp-reserving.git
cd comp-reserving
npm install
docker compose up -d --wait   # creates the tables and demo data
npm run build
npm start                     # http://localhost:3000
```

The defaults work without configuration; to change them, copy `.env.example` to `.env`.
To reset the database: `docker compose down -v`, then start it again.

### Without Docker

Requires Node.js 22.9+ and PostgreSQL 16 or 17.

1. Download the project and create the database:

   ```bash
   git clone https://github.com/Nur-strato/comp-reserving.git
   cd comp-reserving
   createdb -h localhost -U postgres comp_reserving
   psql -h localhost -U postgres -d comp_reserving -f db/01_schema.sql
   psql -h localhost -U postgres -d comp_reserving -f db/02_seed.sql
   ```

   Or in pgAdmin: create a database named `comp_reserving`, open the Query Tool, then open and
   run `db/01_schema.sql` and `db/02_seed.sql`.

2. Create a file named `.env` in the project folder, with your own PostgreSQL password:

   ```
   DATABASE_URL=postgres://postgres:YOUR_PASSWORD@localhost:5432/comp_reserving
   ```

3. Start the site:

   ```bash
   npm install
   npm run build
   npm start                     # http://localhost:3000
   ```

## Project structure

| Path | Contents |
| --- | --- |
| `db/` | all SQL: schema, demo data, queries, transactions, import/export |
| `backup/` | backup and restore scripts |
| `src/` | server: `index.ts` (API), `db.ts` (connection and transactions) |
| `public/` | web page |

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

### Relationships

| Relationship | Type | How it is implemented |
| --- | --- | --- |
| club → zones | one-to-many | `zones.club_id` |
| zone → computers | one-to-many | `computers.zone_id` |
| customers ↔ computers | many-to-many | through `bookings` |
| booking → payment | one-to-zero-or-one | `payments.booking_id` is `UNIQUE` |

### Normalization

- **1NF:** every column holds one value; each computer is its own row, not a list inside a zone.
- **2NF:** no column depends on only part of a key. For example, a zone is identified by club
  and name together, and its price depends on both: "Standard" costs differently in each club.
- **3NF:** the price belongs to the zone and customer data to the customer, so neither is
  repeated in computers or bookings.
- **Deliberate exception:** `bookings.total_price` keeps the price at the moment of booking,
  because zone prices can change later.

### Rules enforced by the database

- **No double booking.** An `EXCLUDE` constraint forbids overlapping active bookings of one
  computer, even when two requests arrive at the same time.
- **Correct price.** A trigger calculates it from the zone price and the duration.
- **Valid data.** `CHECK` constraints limit the duration (1–12 hours), phone format, status
  and payment method.
- **View** `booking_details` joins all six tables for the bookings list.

## SQL scripts

`db/` is available inside the database container, so any script can be run like this:

```bash
docker compose exec db psql -U student -d comp_reserving -f /db/queries_basic.sql
```

Without Docker, from the project folder:

```bash
psql -h localhost -U postgres -d comp_reserving -f db/queries_basic.sql
```

Some scripts use `psql` commands such as `\copy` and `\echo`, so run them in `psql`, not in the
pgAdmin Query Tool.

| File | Contents |
| --- | --- |
| `db/01_schema.sql` | tables, constraints, indexes, trigger, view (runs automatically) |
| `db/02_seed.sql` | fictional demo data (runs automatically) |
| `db/data_operations.sql` | `INSERT`, `UPDATE`, `DELETE`, upsert |
| `db/queries_basic.sql` | filtering, sorting, search, simple joins, counting |
| `db/queries_advanced.sql` | `HAVING`, subqueries, CTE, window functions, `EXCEPT`, `NOT EXISTS` |
| `db/joins.sql` | `INNER`, `LEFT`, `RIGHT`, `FULL`, `CROSS` and self join |
| `db/transactions.sql` | `COMMIT`, `ROLLBACK`, `SAVEPOINT`, `FOR UPDATE`, isolation level |
| `db/performance.sql` | queries with and without indexes |
| `db/permissions.sql` | roles, users, `GRANT`, `REVOKE` |
| `db/nosql_jsonb.sql` | documents in PostgreSQL with `JSONB` |
| `db/import_export/import_export.sql` | loading CSV files and exporting a report |

To look at the structure, open `psql` with
`docker compose exec db psql -U student -d comp_reserving` and use `\dt` (tables),
`\d bookings` (one table), `\dv` (views) and `\du` (users).

To use pgAdmin with the Docker database, register a server with host `localhost`, port `5440`, and
`student` as both username and password.

### Transactions

Creating a booking involves two tables: the customer and the booking are saved together or
not at all. Paying and cancelling lock the booking row first, so a booking cannot be paid and
cancelled at the same moment. `transactions.sql` shows these ideas step by step; one error in
its output is expected, because it demonstrates recovery with `SAVEPOINT`.
Saved output: [transactions_output.txt](db/docs/transactions_output.txt).

### Index performance

Measured with `EXPLAIN ANALYZE` on about 48,000 temporary bookings:

| Query | Without index | With index |
| --- | --- | --- |
| Bookings of one customer | 6.1 ms (Seq Scan) | 0.3 ms (Bitmap Index Scan) |
| Bookings of one day | 8.7 ms (Seq Scan) | 0.3 ms (Index Scan) |

Without an index PostgreSQL reads the whole table; with one it goes straight to the matching
rows. This is a single run, so exact times will differ on another computer.
Full plans: [performance_output.txt](db/docs/performance_output.txt).

### Users and permissions

| Role | Can do | Cannot do |
| --- | --- | --- |
| `club_analyst` | read clubs, computers, bookings and payments | see customers' personal data |
| `club_manager` | read everything, add customers, bookings and payments, cancel bookings | change prices |

Users get permissions through these group roles. The three "permission denied" errors in the
output of `permissions.sql` are expected: they prove that the limits work.

### Why SQL and not NoSQL

| | Relational (this project) | Document NoSQL, e.g. MongoDB |
| --- | --- | --- |
| Structure | fixed tables and columns | documents may have different fields |
| Links between data | foreign keys and joins | usually nested documents |
| Rules | mostly checked by the database | mostly checked by the application |
| Typical use | bookings, payments | catalogues, logs, changing data |

Bookings need strict rules and transactions, so a relational database fits better. For
flexible data, such as computer specifications, PostgreSQL can also store documents:
`nosql_jsonb.sql` shows this with `JSONB`. Other NoSQL types are key-value (Redis),
wide-column (Cassandra) and graph (Neo4j) databases.

### Import and export

The script adds customers and computers from CSV files, skipping existing rows, and exports a
bookings report, `bookings_report.csv`. With Docker, copy it out of the container:

```bash
docker compose cp db:/bookings_report.csv .
```

### Backup and restore

```bash
./backup/backup.sh         # pg_dump to backup/comp_reserving.dump
./backup/restore_test.sh   # restores it into a separate database and shows the row counts
```

The restore test never touches the main database. These scripts use Docker; without it, the same
backup is made with `pg_dump -h localhost -U postgres -d comp_reserving -Fc -f comp_reserving.dump`.

## Course topics

| Week | Topic | Where |
| --- | --- | --- |
| 1 | Introduction to relational databases | sections "Database" and "Why SQL and not NoSQL" |
| 2 | Installing PostgreSQL and pgAdmin | `docker-compose.yml`, section "SQL scripts" |
| 3 | Basic psql commands | section "SQL scripts" |
| 4 | First SQL query | `db/queries_basic.sql` |
| 5 | Databases | `docker-compose.yml`, `backup/restore_test.sh` |
| 6–8 | Tables, data types, constraints, keys, relationships | `db/01_schema.sql` |
| 9 | Database design | ER diagram, section "Normalization" |
| 10 | Viewing database and table structure | section "SQL scripts" |
| 11 | Data operations | `db/02_seed.sql`, `db/data_operations.sql` |
| 12 | Querying data | `db/queries_basic.sql` |
| 13 | Aggregate functions | `db/queries_basic.sql`, `db/queries_advanced.sql` |
| 14 | Joining tables | `db/joins.sql` |
| 15 | Advanced querying | `db/queries_advanced.sql` |
| 16 | Transactions and ACID | `db/transactions.sql`, `src/index.ts` |
| 17 | Import, export, backup | `db/import_export/`, `backup/` |

Learning outcomes outside the weekly list: indexes and performance (`db/performance.sql`),
users and permissions (`db/permissions.sql`), basic NoSQL concepts (`db/nosql_jsonb.sql`).

## Oracle learning progress

My current progress on Oracle University:

![Oracle University progress](oracle_progress.png)

## Limitations

This is a study project: there is no login, and payment only records a row in the database.
