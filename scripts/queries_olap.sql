SET search_path TO library_olap;

SELECT
    dd.year_number,
    dd.month_number,
    dc.category_name,
    SUM(fl.loan_count) AS total_loans
FROM fact_loans fl
JOIN dim_date dd ON dd.date_key = fl.loan_date_key
JOIN dim_book db ON db.book_key = fl.book_key
JOIN dim_category dc ON dc.category_key = db.category_key
GROUP BY dd.year_number, dd.month_number, dc.category_name
ORDER BY dd.year_number, dd.month_number, total_loans DESC;


SELECT
    da.full_name AS author_name,
    ROUND(SUM(fl.loan_count * ba.author_weight), 2) AS weighted_loans
FROM fact_loans fl
JOIN bridge_book_author ba ON ba.book_key = fl.book_key
JOIN dim_author da ON da.author_key = ba.author_key
GROUP BY da.full_name
ORDER BY weighted_loans DESC;


SELECT
    dbr.branch_name,
    SUM(fl.loan_count) AS total_loans,
    ROUND(100.0 * SUM(CASE WHEN fl.is_returned_late THEN fl.loan_count ELSE 0 END) / NULLIF(SUM(fl.loan_count), 0), 1) AS late_return_pct,
    COALESCE(ff.fines_collected, 0) AS fines_collected
FROM fact_loans fl
JOIN dim_branch dbr ON dbr.branch_key = fl.branch_key
LEFT JOIN (
    SELECT branch_key, SUM(fine_paid_total) AS fines_collected
    FROM fact_fines_daily
    GROUP BY branch_key
) ff ON ff.branch_key = dbr.branch_key
GROUP BY dbr.branch_name, ff.fines_collected
ORDER BY total_loans DESC;


SELECT
    member_email,
    membership_status,
    start_date,
    COALESCE(end_date, CURRENT_DATE) AS effective_end_date,
    is_current
FROM dim_member
ORDER BY member_email, start_date;