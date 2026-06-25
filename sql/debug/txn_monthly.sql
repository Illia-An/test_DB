-- txn_monthly CTE only — debug Step 2.2 (read-only)
WITH txn_monthly AS (
    SELECT
        StoreID,
        YEAR(sale_Date) AS [Year],
        MONTH(sale_Date) AS [Month],
        AVG(CAST(TRHE_StoredTime AS FLOAT)) AS TTS,
        SUM(CASE WHEN TRHE_SalesType IN (2, 3) THEN TRHE_Transaction ELSE 0 END) AS DeliveryTxnCount,
        SUM(CASE WHEN TRHE_SalesType NOT IN (2, 3) OR TRHE_SalesType IS NULL THEN TRHE_Transaction ELSE 0 END) AS CounterTxnCount
    FROM dbo.AABO_TransH
    WHERE StoreID < 500
    GROUP BY StoreID, YEAR(sale_Date), MONTH(sale_Date)
)
SELECT * FROM txn_monthly
WHERE StoreID = 107 AND [Year] = 2026 AND [Month] = 6;
