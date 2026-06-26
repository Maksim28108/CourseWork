SET search_path TO library_olap;

BEGIN;

DROP TABLE IF EXISTS src_books;
CREATE TEMP TABLE src_books (
    isbn varchar, title varchar, publisher_name varchar, publisher_country varchar,
    category_name varchar, publication_year smallint
);
\copy src_books FROM 'scripts/etl_staging/books.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS src_book_authors;
CREATE TEMP TABLE src_book_authors (
    isbn varchar, full_name varchar, authors_per_book bigint
);
\copy src_book_authors FROM 'scripts/etl_staging/book_authors.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS src_branches;
CREATE TEMP TABLE src_branches (branch_name varchar, address varchar);
\copy src_branches FROM 'scripts/etl_staging/branches.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS src_staff;
CREATE TEMP TABLE src_staff (staff_email varchar, full_name varchar, role varchar, branch_name varchar);
\copy src_staff FROM 'scripts/etl_staging/staff.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS src_members;
CREATE TEMP TABLE src_members (member_email varchar, full_name varchar, membership_status varchar, registration_date date);
\copy src_members FROM 'scripts/etl_staging/members.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS src_loans;
CREATE TEMP TABLE src_loans (
    loan_id integer, loan_date date, return_date date, status varchar,
    isbn varchar, member_email varchar, staff_email varchar, branch_name varchar
);
\copy src_loans FROM 'scripts/etl_staging/loans.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS src_fines;
CREATE TEMP TABLE src_fines (loan_date date, member_email varchar, branch_name varchar, amount numeric, paid boolean);
\copy src_fines FROM 'scripts/etl_staging/fines.csv' WITH (FORMAT csv, HEADER true)

INSERT INTO dim_date (date_key, full_date, day_number, month_number, month_name, quarter_number, year_number, is_weekend)
SELECT
    TO_CHAR(d, 'YYYYMMDD')::INTEGER,
    d,
    EXTRACT(DAY FROM d)::SMALLINT,
    EXTRACT(MONTH FROM d)::SMALLINT,
    TRIM(TO_CHAR(d, 'Month')),
    EXTRACT(QUARTER FROM d)::SMALLINT,
    EXTRACT(YEAR FROM d)::SMALLINT,
    EXTRACT(ISODOW FROM d) IN (6, 7)
FROM generate_series('2020-01-01'::DATE, '2030-12-31'::DATE, '1 day') AS d
ON CONFLICT (full_date) DO NOTHING;


INSERT INTO dim_publisher (publisher_name, country)
SELECT DISTINCT publisher_name, publisher_country FROM src_books
ON CONFLICT (publisher_name) DO NOTHING;

INSERT INTO dim_category (category_name)
SELECT DISTINCT category_name FROM src_books
ON CONFLICT (category_name) DO NOTHING;

INSERT INTO dim_branch (branch_name, address)
SELECT DISTINCT branch_name, address FROM src_branches
ON CONFLICT (branch_name) DO NOTHING;

INSERT INTO dim_author (full_name)
SELECT DISTINCT full_name FROM src_book_authors
ON CONFLICT (full_name) DO NOTHING;

INSERT INTO dim_book (isbn, title, publisher_key, category_key, publication_year)
SELECT sb.isbn, sb.title, p.publisher_key, c.category_key, sb.publication_year
FROM src_books sb
JOIN dim_publisher p ON p.publisher_name = sb.publisher_name
JOIN dim_category c ON c.category_name = sb.category_name
ON CONFLICT (isbn) DO NOTHING;

INSERT INTO bridge_book_author (book_key, author_key, author_weight)
SELECT DISTINCT db.book_key, da.author_key, ROUND(1.0 / sba.authors_per_book, 3)
FROM src_book_authors sba
JOIN dim_book db ON db.isbn = sba.isbn
JOIN dim_author da ON da.full_name = sba.full_name
ON CONFLICT (book_key, author_key) DO NOTHING;

INSERT INTO dim_staff (staff_email, full_name, role, branch_key)
SELECT ss.staff_email, ss.full_name, ss.role, db.branch_key
FROM src_staff ss
JOIN dim_branch db ON db.branch_name = ss.branch_name
ON CONFLICT (staff_email) DO NOTHING;


UPDATE dim_member dm
SET end_date = CURRENT_DATE - 1, is_current = FALSE
FROM src_members sm
WHERE dm.member_email = sm.member_email
  AND dm.is_current = TRUE
  AND dm.membership_status <> sm.membership_status;

INSERT INTO dim_member (member_email, full_name, membership_status, registration_date, start_date, end_date, is_current)
SELECT sm.member_email, sm.full_name, sm.membership_status, sm.registration_date, sm.registration_date, NULL, TRUE
FROM src_members sm
WHERE NOT EXISTS (
    SELECT 1 FROM dim_member dm WHERE dm.member_email = sm.member_email
);

INSERT INTO dim_member (member_email, full_name, membership_status, registration_date, start_date, end_date, is_current)
SELECT sm.member_email, sm.full_name, sm.membership_status, sm.registration_date, CURRENT_DATE, NULL, TRUE
FROM src_members sm
WHERE EXISTS (
    SELECT 1 FROM dim_member dm
    WHERE dm.member_email = sm.member_email AND dm.is_current = FALSE
)
AND NOT EXISTS (
    SELECT 1 FROM dim_member dm
    WHERE dm.member_email = sm.member_email AND dm.is_current = TRUE
);

INSERT INTO fact_loans (loan_date_key, return_date_key, book_key, member_key, staff_key, branch_key,
                          loan_count, days_borrowed, is_returned_late, is_currently_open)
SELECT
    TO_CHAR(sl.loan_date, 'YYYYMMDD')::INTEGER,
    CASE WHEN sl.return_date IS NOT NULL THEN TO_CHAR(sl.return_date, 'YYYYMMDD')::INTEGER END,
    db.book_key,
    dm.member_key,
    ds.staff_key,
    dbr.branch_key,
    1,
    CASE WHEN sl.return_date IS NOT NULL THEN (sl.return_date - sl.loan_date) END,
    sl.status = 'overdue' OR (sl.return_date IS NOT NULL AND sl.status = 'returned' AND sl.return_date > sl.loan_date + 14),
    sl.status = 'open'
FROM src_loans sl
JOIN dim_book db ON db.isbn = sl.isbn
JOIN dim_member dm ON dm.member_email = sl.member_email AND dm.is_current = TRUE
JOIN dim_staff ds ON ds.staff_email = sl.staff_email
JOIN dim_branch dbr ON dbr.branch_name = sl.branch_name
ON CONFLICT (loan_date_key, book_key, member_key, branch_key) DO NOTHING;

INSERT INTO fact_fines_daily (date_key, member_key, branch_key, fine_count, fine_amount_total, fine_paid_total)
SELECT
    TO_CHAR(sf.loan_date, 'YYYYMMDD')::INTEGER,
    dm.member_key,
    dbr.branch_key,
    COUNT(*),
    SUM(sf.amount),
    SUM(CASE WHEN sf.paid THEN sf.amount ELSE 0 END)
FROM src_fines sf
JOIN dim_member dm ON dm.member_email = sf.member_email AND dm.is_current = TRUE
JOIN dim_branch dbr ON dbr.branch_name = sf.branch_name
GROUP BY 1, dm.member_key, dbr.branch_key
ON CONFLICT (date_key, member_key, branch_key) DO UPDATE
    SET fine_count = EXCLUDED.fine_count,
        fine_amount_total = EXCLUDED.fine_amount_total,
        fine_paid_total = EXCLUDED.fine_paid_total
    WHERE fact_fines_daily.fine_amount_total IS DISTINCT FROM EXCLUDED.fine_amount_total
       OR fact_fines_daily.fine_paid_total IS DISTINCT FROM EXCLUDED.fine_paid_total;

COMMIT;