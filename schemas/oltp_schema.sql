CREATE SCHEMA IF NOT EXISTS library_oltp;
SET search_path TO library_oltp;

CREATE TABLE publishers (
    publisher_id    SERIAL PRIMARY KEY,
    name            VARCHAR(150) NOT NULL UNIQUE,
    country         VARCHAR(80)
);

CREATE TABLE categories (
    category_id     SERIAL PRIMARY KEY,
    name            VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE branches (
    branch_id       SERIAL PRIMARY KEY,
    name            VARCHAR(120) NOT NULL UNIQUE,
    address         VARCHAR(200),
    phone           VARCHAR(30)
);

CREATE TABLE authors (
    author_id       SERIAL PRIMARY KEY,
    first_name      VARCHAR(80) NOT NULL,
    last_name       VARCHAR(80) NOT NULL,
    birth_year      SMALLINT,
    UNIQUE (first_name, last_name)
);

CREATE TABLE books (
    book_id             SERIAL PRIMARY KEY,
    isbn                VARCHAR(20) NOT NULL UNIQUE,
    title               VARCHAR(250) NOT NULL,
    publisher_id        INTEGER NOT NULL REFERENCES publishers(publisher_id),
    category_id         INTEGER NOT NULL REFERENCES categories(category_id),
    publication_year    SMALLINT,
    total_copies        SMALLINT NOT NULL DEFAULT 0 CHECK (total_copies >= 0)
);

CREATE TABLE book_authors (
    book_id     INTEGER NOT NULL REFERENCES books(book_id) ON DELETE CASCADE,
    author_id   INTEGER NOT NULL REFERENCES authors(author_id) ON DELETE CASCADE,
    PRIMARY KEY (book_id, author_id)
);

CREATE TABLE book_copies (
    copy_id         SERIAL PRIMARY KEY,
    book_id         INTEGER NOT NULL REFERENCES books(book_id) ON DELETE CASCADE,
    branch_id       INTEGER NOT NULL REFERENCES branches(branch_id),
    copy_number     SMALLINT NOT NULL,
    status          VARCHAR(20) NOT NULL DEFAULT 'available'
                        CHECK (status IN ('available', 'on_loan', 'lost', 'damaged', 'withdrawn')),
    UNIQUE (book_id, branch_id, copy_number)
);


CREATE TABLE staff (
    staff_id        SERIAL PRIMARY KEY,
    email           VARCHAR(150) NOT NULL UNIQUE,
    first_name      VARCHAR(80) NOT NULL,
    last_name       VARCHAR(80) NOT NULL,
    role            VARCHAR(50) NOT NULL,
    branch_id       INTEGER NOT NULL REFERENCES branches(branch_id)
);

CREATE TABLE members (
    member_id           SERIAL PRIMARY KEY,
    email               VARCHAR(150) NOT NULL UNIQUE,
    first_name          VARCHAR(80) NOT NULL,
    last_name           VARCHAR(80) NOT NULL,
    phone               VARCHAR(30),
    registration_date   DATE NOT NULL,
    membership_status   VARCHAR(20) NOT NULL DEFAULT 'active'
                            CHECK (membership_status IN ('active', 'suspended', 'expired'))
);


CREATE TABLE loans (
    loan_id         SERIAL PRIMARY KEY,
    copy_id         INTEGER NOT NULL REFERENCES book_copies(copy_id),
    member_id       INTEGER NOT NULL REFERENCES members(member_id),
    staff_id        INTEGER NOT NULL REFERENCES staff(staff_id),
    loan_date       DATE NOT NULL,
    due_date        DATE NOT NULL,
    return_date     DATE,
    status          VARCHAR(20) NOT NULL DEFAULT 'open'
                        CHECK (status IN ('open', 'returned', 'overdue', 'lost')),
    UNIQUE (copy_id, member_id, loan_date)
);

CREATE TABLE reservations (
    reservation_id      SERIAL PRIMARY KEY,
    book_id             INTEGER NOT NULL REFERENCES books(book_id),
    member_id           INTEGER NOT NULL REFERENCES members(member_id),
    reservation_date    DATE NOT NULL,
    status              VARCHAR(20) NOT NULL DEFAULT 'pending'
                            CHECK (status IN ('pending', 'fulfilled', 'cancelled', 'expired')),
    UNIQUE (book_id, member_id, reservation_date)
);

CREATE TABLE fines (
    fine_id         SERIAL PRIMARY KEY,
    loan_id         INTEGER NOT NULL REFERENCES loans(loan_id),
    amount          NUMERIC(8,2) NOT NULL CHECK (amount >= 0),
    paid            BOOLEAN NOT NULL DEFAULT FALSE,
    paid_date       DATE,
    UNIQUE (loan_id)
);


CREATE INDEX idx_loans_member ON loans(member_id);
CREATE INDEX idx_loans_copy ON loans(copy_id);
CREATE INDEX idx_loans_dates ON loans(loan_date, due_date);
CREATE INDEX idx_books_category ON books(category_id);
CREATE INDEX idx_copies_book ON book_copies(book_id);