-- complaint_monthly CTE only — debug Step 2.2 (read-only)
WITH complaint_monthly AS (
    SELECT
        StoreIndex AS StoreID,
        YEAR(ComplaintDate) AS [Year],
        MONTH(ComplaintDate) AS [Month],
        SUM(CASE WHEN ComplaintType LIKE '%Delivery%' THEN 1 ELSE 0 END) AS DeliveryComplaints,
        SUM(CASE WHEN ComplaintType NOT LIKE '%Delivery%' OR ComplaintType IS NULL THEN 1 ELSE 0 END) AS CounterComplaints
    FROM tbl_Complaint
    WHERE StoreIndex < 500
    GROUP BY StoreIndex, YEAR(ComplaintDate), MONTH(ComplaintDate)
)
SELECT * FROM complaint_monthly
WHERE StoreID = 107 AND [Year] = 2026 AND [Month] = 6;
