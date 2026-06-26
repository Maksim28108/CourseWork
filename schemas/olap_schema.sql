CREATE SCHEMA IF NOT EXISTS library_olap;
SET search_path TO library_olap;



CREATE TABLE dim_date (
    date_key        INTEGER PRIMARY KEY,       
    full_date       DATE NOT NULL UNIQUE,
    day_number      SMALLINT NOT NULL,
    month_number    SMALLINT NOT NULL,
    month_name      VARCHAR(20) NOT NULL,
    quarter_number  SMALLINT NOT NULL,
    year_number     SMALLINT NOT NULL,
    is_weekend      BOOLEAN NOT NULL
);

CREATE TABLE dim_publisher (
    publisher_key   SERIAL PRIMARY KEY,
    publisher_name  VARCHAR(150) NOT NULL UNIQUE,
    country         VARCHAR(80)
);

CREATE TABLE dim_category (
    category_key    SERIAL PRIMARY KEY,
    category_name   VARCHAR(100) NOT NULL UNIQUE
);


CREATE TABLE dim_book (
    book_key            SERIAL PRIMARY KEY,
    isbn                VARCHAR(20) NOT NULL UNIQUE,
    title               VARCHAR(250) NOT NULL,
    publisher_key       INTEGER NOT NULL REFERENCES dim_publisher(publisher_key),
    category_key        INTEGER NOT NULL REFERENCES dim_category(category_key),
    publication_year    SMALLINT
);

CREATE TABLE dim_author (
    author_key      SERIAL PRIMARY KEY,
    full_name       VARCHAR(160) NOT NULL UNIQUE
);

CREATE TABLE bridge_book_author (
    book_key        INTEGER NOT NULL REFERENCES dim_book(book_key),
    author_key      INTEGER NOT NULL REFERENCES dim_author(author_key),
    author_weight   NUMERIC(4,3) NOT NULL DEFAULT 1.0,  
    PRIMARY KEY (book_key, author_key)
);

CREATE TABLE dim_branch (
    branch_key      SERIAL PRIMARY KEY,
    branch_name     VARCHAR(120) NOT NULL UNIQUE,
    address         VARCHAR(200)
);

CREATE TABLE dim_staff (
    staff_key       SERIAL PRIMARY KEY,
    staff_email     VARCHAR(150) NOT NULL UNIQUE,
    full_name       VARCHAR(160) NOT NULL,
    role            VARCHAR(50) NOT NULL,
    branch_key      INTEGER NOT NULL REFERENCES dim_branch(branch_key)
);

CREATE TABLE dim_member (
    member_key          SERIAL PRIMARY KEY,     
    member_email        VARCHAR(150) NOT NULL,  
    full_name            VARCHAR(160) NOT NULL,
    membership_status    VARCHAR(20) NOT NULL,
    registration_date    DATE NOT NULL,
    start_date            DATE NOT NULL,
    end_date              DATE,                  
    is_current             BOOLEAN NOT NULL DEFAULT TRUE
);
CREATE INDEX idx_dim_member_current ON dim_member(member_email, is_current);
CREATE UNIQUE INDEX idx_dim_member_one_current ON dim_member(member_email) WHERE is_current;


CREATE TABLE fact_loans (
    loan_date_key       INTEGER NOT NULL REFERENCES dim_date(date_key),
    return_date_key     INTEGER REFERENCES dim_date(date_key),
    book_key            INTEGER NOT NULL REFERENCES dim_book(book_key),
    member_key          INTEGER NOT NULL REFERENCES dim_member(member_key),
    staff_key           INTEGER NOT NULL REFERENCES dim_staff(staff_key),
    branch_key          INTEGER NOT NULL REFERENCES dim_branch(branch_key),
    loan_count          SMALLINT NOT NULL DEFAULT 1,
    days_borrowed        SMALLINT,               
    is_returned_late      BOOLEAN NOT NULL DEFAULT FALSE,
    is_currently_open      BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (loan_date_key, book_key, member_key, branch_key)
);


CREATE TABLE fact_fines_daily (
    date_key            INTEGER NOT NULL REFERENCES dim_date(date_key),
    member_key          INTEGER NOT NULL REFERENCES dim_member(member_key),
    branch_key          INTEGER NOT NULL REFERENCES dim_branch(branch_key),
    fine_count           SMALLINT NOT NULL DEFAULT 0,
    fine_amount_total     NUMERIC(8,2) NOT NULL DEFAULT 0,
    fine_paid_total        NUMERIC(8,2) NOT NULL DEFAULT 0,
    PRIMARY KEY (date_key, member_key, branch_key)
);

CREATE INDEX idx_fact_loans_book ON fact_loans(book_key);
CREATE INDEX idx_fact_loans_member ON fact_loans(member_key);
CREATE INDEX idx_fact_fines_member ON fact_fines_daily(member_key);