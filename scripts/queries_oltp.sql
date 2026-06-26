SET search_path TO library_oltp;

SELECT
    m.first_name || ' ' || m.last_name AS member_name,
    b.title,
    l.loan_date,
    l.due_date,
    CURRENT_DATE - l.due_date AS days_overdue,
    st.first_name || ' ' || st.last_name AS issued_by
FROM loans l
JOIN book_copies bc ON bc.copy_id = l.copy_id
JOIN books b ON b.book_id = bc.book_id
JOIN members m ON m.member_id = l.member_id
JOIN staff st ON st.staff_id = l.staff_id
WHERE l.return_date IS NULL
  AND l.due_date < CURRENT_DATE
ORDER BY days_overdue DESC;

SELECT
    m.member_id,
    m.first_name || ' ' || m.last_name AS member_name,
    m.membership_status,
    COUNT(f.fine_id) AS fines_count,
    COALESCE(SUM(f.amount), 0) AS total_fines,
    COALESCE(SUM(f.amount) FILTER (WHERE NOT f.paid), 0) AS outstanding_amount
FROM members m
LEFT JOIN loans l ON l.member_id = m.member_id
LEFT JOIN fines f ON f.loan_id = l.loan_id
GROUP BY m.member_id, m.first_name, m.last_name, m.membership_status
ORDER BY outstanding_amount DESC;

SELECT
    b.isbn,
    b.title,
    p.name AS publisher,
    cat.name AS category,
    b.total_copies
FROM books b
JOIN publishers p ON p.publisher_id = b.publisher_id
JOIN categories cat ON cat.category_id = b.category_id
WHERE NOT EXISTS (
    SELECT 1
    FROM loans l
    JOIN book_copies bc ON bc.copy_id = l.copy_id
    WHERE bc.book_id = b.book_id
)
ORDER BY b.title;

SELECT
    br.name AS branch_name,
    COUNT(*) AS total_copies,
    COUNT(*) FILTER (WHERE bc.status = 'available') AS available,
    COUNT(*) FILTER (WHERE bc.status = 'on_loan') AS on_loan
FROM book_copies bc
JOIN branches br ON br.branch_id = bc.branch_id
GROUP BY br.name
ORDER BY br.name;