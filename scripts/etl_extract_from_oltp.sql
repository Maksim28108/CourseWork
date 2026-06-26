SET search_path TO library_oltp;
 
\copy (SELECT b.isbn, b.title, p.name AS publisher_name, p.country AS publisher_country, c.name AS category_name, b.publication_year FROM books b JOIN publishers p ON p.publisher_id = b.publisher_id JOIN categories c ON c.category_id = b.category_id) TO 'scripts/etl_staging/books.csv' WITH (FORMAT csv, HEADER true)
 
\copy (SELECT b.isbn, a.first_name || ' ' || a.last_name AS full_name, COUNT(*) OVER (PARTITION BY ba.book_id) AS authors_per_book FROM book_authors ba JOIN books b ON b.book_id = ba.book_id JOIN authors a ON a.author_id = ba.author_id) TO 'scripts/etl_staging/book_authors.csv' WITH (FORMAT csv, HEADER true)
 
\copy (SELECT name AS branch_name, address FROM branches) TO 'scripts/etl_staging/branches.csv' WITH (FORMAT csv, HEADER true)
 
\copy (SELECT s.email AS staff_email, s.first_name || ' ' || s.last_name AS full_name, s.role, br.name AS branch_name FROM staff s JOIN branches br ON br.branch_id = s.branch_id) TO 'scripts/etl_staging/staff.csv' WITH (FORMAT csv, HEADER true)
 
\copy (SELECT email AS member_email, first_name || ' ' || last_name AS full_name, membership_status, registration_date FROM members) TO 'scripts/etl_staging/members.csv' WITH (FORMAT csv, HEADER true)
 
\copy (SELECT l.loan_id, l.loan_date, l.return_date, l.status, b.isbn, m.email AS member_email, s.email AS staff_email, br.name AS branch_name FROM loans l JOIN book_copies bc ON bc.copy_id = l.copy_id JOIN books b ON b.book_id = bc.book_id JOIN branches br ON br.branch_id = bc.branch_id JOIN members m ON m.member_id = l.member_id JOIN staff s ON s.staff_id = l.staff_id) TO 'scripts/etl_staging/loans.csv' WITH (FORMAT csv, HEADER true)
 
\copy (SELECT l.loan_date, m.email AS member_email, br.name AS branch_name, f.amount, f.paid FROM fines f JOIN loans l ON l.loan_id = f.loan_id JOIN book_copies bc ON bc.copy_id = l.copy_id JOIN branches br ON br.branch_id = bc.branch_id JOIN members m ON m.member_id = l.member_id) TO 'scripts/etl_staging/fines.csv' WITH (FORMAT csv, HEADER true)
 