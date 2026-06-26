SET search_path TO library_oltp;

DROP TABLE IF EXISTS stg_catalog;
CREATE TEMP TABLE stg_catalog (
    isbn                VARCHAR(20),
    title               VARCHAR(250),
    publisher_name      VARCHAR(150),
    publisher_country   VARCHAR(80),
    category_name       VARCHAR(100),
    publication_year    SMALLINT,
    total_copies        SMALLINT,
    authors             VARCHAR(300)   
);
\copy stg_catalog FROM 'data/catalog.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS stg_branches_staff;
CREATE TEMP TABLE stg_branches_staff (
    branch_name     VARCHAR(120),
    branch_address  VARCHAR(200),
    branch_phone    VARCHAR(30),
    staff_email     VARCHAR(150),
    staff_first_name VARCHAR(80),
    staff_last_name  VARCHAR(80),
    staff_role       VARCHAR(50)
);
\copy stg_branches_staff FROM 'data/branches_staff.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS stg_inventory;
CREATE TEMP TABLE stg_inventory (
    isbn          VARCHAR(20),
    branch_name   VARCHAR(120),
    copy_number   SMALLINT,
    status        VARCHAR(20)
);
\copy stg_inventory FROM 'data/inventory.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS stg_members;
CREATE TEMP TABLE stg_members (
    email               VARCHAR(150),
    first_name          VARCHAR(80),
    last_name           VARCHAR(80),
    phone               VARCHAR(30),
    registration_date   DATE,
    membership_status   VARCHAR(20)
);
\copy stg_members FROM 'data/members.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS stg_circulation;
CREATE TEMP TABLE stg_circulation (
    isbn            VARCHAR(20),
    copy_number     SMALLINT,
    branch_name     VARCHAR(120),
    member_email    VARCHAR(150),
    staff_email     VARCHAR(150),
    loan_date       DATE,
    due_date        DATE,
    return_date     DATE,
    loan_status     VARCHAR(20),
    fine_amount     NUMERIC(8,2),
    fine_paid       BOOLEAN,
    fine_paid_date  DATE
);
\copy stg_circulation FROM 'data/circulation.csv' WITH (FORMAT csv, HEADER true)

DROP TABLE IF EXISTS stg_reservations;
CREATE TEMP TABLE stg_reservations (
    isbn               VARCHAR(20),
    member_email       VARCHAR(150),
    reservation_date   DATE,
    status             VARCHAR(20)
);
\copy stg_reservations FROM 'data/reservations.csv' WITH (FORMAT csv, HEADER true)


INSERT INTO publishers (name, country)
SELECT DISTINCT publisher_name, publisher_country FROM stg_catalog
ON CONFLICT (name) DO NOTHING;

INSERT INTO categories (name)
SELECT DISTINCT category_name FROM stg_catalog
ON CONFLICT (name) DO NOTHING;

INSERT INTO branches (name, address, phone)
SELECT DISTINCT branch_name, branch_address, branch_phone FROM stg_branches_staff
ON CONFLICT (name) DO NOTHING;

INSERT INTO authors (first_name, last_name)
SELECT DISTINCT
    split_part(trim(a.author_name), ' ', 1) AS first_name,
    substr(trim(a.author_name), length(split_part(trim(a.author_name), ' ', 1)) + 2) AS last_name
FROM stg_catalog c
CROSS JOIN LATERAL unnest(string_to_array(c.authors, ';')) AS a(author_name)
ON CONFLICT (first_name, last_name) DO NOTHING;


INSERT INTO books (isbn, title, publisher_id, category_id, publication_year, total_copies)
SELECT
    c.isbn, c.title, p.publisher_id, cat.category_id, c.publication_year, c.total_copies
FROM stg_catalog c
JOIN publishers p ON p.name = c.publisher_name
JOIN categories cat ON cat.name = c.category_name
ON CONFLICT (isbn) DO NOTHING;

INSERT INTO book_authors (book_id, author_id)
SELECT DISTINCT b.book_id, au.author_id
FROM stg_catalog c
CROSS JOIN LATERAL unnest(string_to_array(c.authors, ';')) AS a(author_name)
JOIN books b ON b.isbn = c.isbn
JOIN authors au
    ON au.first_name = split_part(trim(a.author_name), ' ', 1)
   AND au.last_name = substr(trim(a.author_name), length(split_part(trim(a.author_name), ' ', 1)) + 2)
ON CONFLICT (book_id, author_id) DO NOTHING;

INSERT INTO staff (email, first_name, last_name, role, branch_id)
SELECT s.staff_email, s.staff_first_name, s.staff_last_name, s.staff_role, br.branch_id
FROM stg_branches_staff s
JOIN branches br ON br.name = s.branch_name
ON CONFLICT (email) DO NOTHING;

INSERT INTO members (email, first_name, last_name, phone, registration_date, membership_status)
SELECT email, first_name, last_name, phone, registration_date, membership_status
FROM stg_members
ON CONFLICT (email) DO NOTHING;

INSERT INTO book_copies (book_id, branch_id, copy_number, status)
SELECT b.book_id, br.branch_id, i.copy_number, i.status
FROM stg_inventory i
JOIN books b ON b.isbn = i.isbn
JOIN branches br ON br.name = i.branch_name
ON CONFLICT (book_id, branch_id, copy_number) DO NOTHING;

INSERT INTO loans (copy_id, member_id, staff_id, loan_date, due_date, return_date, status)
SELECT bc.copy_id, m.member_id, st.staff_id, ci.loan_date, ci.due_date, ci.return_date, ci.loan_status
FROM stg_circulation ci
JOIN books b ON b.isbn = ci.isbn
JOIN branches br ON br.name = ci.branch_name
JOIN book_copies bc ON bc.book_id = b.book_id AND bc.branch_id = br.branch_id AND bc.copy_number = ci.copy_number
JOIN members m ON m.email = ci.member_email
JOIN staff st ON st.email = ci.staff_email
ON CONFLICT (copy_id, member_id, loan_date) DO NOTHING;

INSERT INTO fines (loan_id, amount, paid, paid_date)
SELECT l.loan_id, ci.fine_amount, COALESCE(ci.fine_paid, FALSE), ci.fine_paid_date
FROM stg_circulation ci
JOIN books b ON b.isbn = ci.isbn
JOIN branches br ON br.name = ci.branch_name
JOIN book_copies bc ON bc.book_id = b.book_id AND bc.branch_id = br.branch_id AND bc.copy_number = ci.copy_number
JOIN members m ON m.email = ci.member_email
JOIN loans l ON l.copy_id = bc.copy_id AND l.member_id = m.member_id AND l.loan_date = ci.loan_date
WHERE ci.fine_amount IS NOT NULL
ON CONFLICT (loan_id) DO NOTHING;

INSERT INTO reservations (book_id, member_id, reservation_date, status)
SELECT b.book_id, m.member_id, r.reservation_date, r.status
FROM stg_reservations r
JOIN books b ON b.isbn = r.isbn
JOIN members m ON m.email = r.member_email
ON CONFLICT (book_id, member_id, reservation_date) DO NOTHING;