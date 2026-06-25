-- find_sparse_cases.sql — Step 4.2 (read-only, no INSERT)
-- Discover sparse rows on real AP data; F5 checklist before Execute.

-- ---------------------------------------------------------------------------
-- Case A: Store with survey, without txn for same month → TTS = NULL in join
-- ---------------------------------------------------------------------------
WITH survey_monthly AS (
    SELECT
        PrintStore AS StoreID,
        YEAR(PrintDate) AS [Year],
        MONTH(PrintDate) AS [Month],
        COUNT(*) AS SurveyVolume
    FROM McWeb_Survey
    WHERE PrintStore > 0 AND PrintStore < 500
    GROUP BY PrintStore, YEAR(PrintDate), MONTH(PrintDate)
),
txn_monthly AS (
    SELECT
        StoreID,
        YEAR(sale_Date) AS [Year],
        MONTH(sale_Date) AS [Month]
    FROM dbo.AABO_TransH
    WHERE StoreID > 0 AND StoreID < 500
    GROUP BY StoreID, YEAR(sale_Date), MONTH(sale_Date)
)
SELECT TOP 10
    s.StoreID,
    s.[Year],
    s.[Month],
    s.SurveyVolume,
    'TTS expected NULL (no txn)' AS Note
FROM survey_monthly s
LEFT JOIN txn_monthly t
    ON s.StoreID = t.StoreID AND s.[Year] = t.[Year] AND s.[Month] = t.[Month]
WHERE t.StoreID IS NULL
ORDER BY s.[Year] DESC, s.[Month] DESC, s.SurveyVolume DESC;

-- Documented example: StoreID=65, Year=2026, Month=6 (SurveyVolume=14, no txn)

-- ---------------------------------------------------------------------------
-- Case B: DeliveryTxnCount = 0 → CustIssueDelivery = NULL in store_metric_monthly
-- ---------------------------------------------------------------------------
SELECT TOP 10
    StoreID,
    YEAR(sale_Date) AS [Year],
    MONTH(sale_Date) AS [Month],
    SUM(CASE WHEN TRHE_SalesType IN (2, 3) THEN TRHE_Transaction ELSE 0 END) AS DeliveryTxnCount,
    SUM(CASE WHEN TRHE_SalesType NOT IN (2, 3) OR TRHE_SalesType IS NULL THEN TRHE_Transaction ELSE 0 END) AS CounterTxnCount
FROM dbo.AABO_TransH
WHERE StoreID > 0 AND StoreID < 500
GROUP BY StoreID, YEAR(sale_Date), MONTH(sale_Date)
HAVING SUM(CASE WHEN TRHE_SalesType IN (2, 3) THEN TRHE_Transaction ELSE 0 END) = 0
   AND SUM(CASE WHEN TRHE_SalesType NOT IN (2, 3) OR TRHE_SalesType IS NULL THEN TRHE_Transaction ELSE 0 END) > 0
ORDER BY [Year] DESC, [Month] DESC;

-- Documented example: StoreID=253, Year=2026, Month=5 (DeliveryTxn=0, CounterTxn=1)

-- ---------------------------------------------------------------------------
-- Verify sparse NULLs in full analytical query (filter documented examples)
-- ---------------------------------------------------------------------------
DECLARE @SatisfactionQuestionID INT = 1;
DECLARE @TopBoxAnswerValue INT = 5;

WITH survey_monthly AS (
    SELECT
        PrintStore AS StoreID,
        YEAR(PrintDate) AS [Year],
        MONTH(PrintDate) AS [Month],
        100.0 * SUM(CASE WHEN Answer_Value = @TopBoxAnswerValue THEN 1 ELSE 0 END)
            / NULLIF(COUNT(*), 0) AS [5Percent],
        COUNT(*) AS SurveyVolume
    FROM McWeb_Survey
    WHERE Question_ID = @SatisfactionQuestionID AND PrintStore < 500
    GROUP BY PrintStore, YEAR(PrintDate), MONTH(PrintDate)
),
complaint_monthly AS (
    SELECT
        StoreIndex AS StoreID,
        YEAR(ComplaintDate) AS [Year],
        MONTH(ComplaintDate) AS [Month],
        SUM(CASE WHEN ComplaintType LIKE '%Delivery%' THEN 1 ELSE 0 END) AS DeliveryComplaints,
        SUM(CASE WHEN ComplaintType NOT LIKE '%Delivery%' OR ComplaintType IS NULL THEN 1 ELSE 0 END) AS CounterComplaints
    FROM tbl_Complaint
    WHERE StoreIndex < 500
    GROUP BY StoreIndex, YEAR(ComplaintDate), MONTH(ComplaintDate)
),
txn_monthly AS (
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
),
joined AS (
    SELECT
        COALESCE(s.StoreID, c.StoreID, t.StoreID) AS StoreID,
        COALESCE(s.[Year], c.[Year], t.[Year]) AS [Year],
        COALESCE(s.[Month], c.[Month], t.[Month]) AS [Month],
        s.[5Percent],
        s.SurveyVolume,
        t.TTS,
        c.DeliveryComplaints,
        c.CounterComplaints,
        t.DeliveryTxnCount,
        t.CounterTxnCount
    FROM survey_monthly s
    FULL OUTER JOIN complaint_monthly c
        ON s.StoreID = c.StoreID AND s.[Year] = c.[Year] AND s.[Month] = c.[Month]
    FULL OUTER JOIN txn_monthly t
        ON COALESCE(s.StoreID, c.StoreID) = t.StoreID
        AND COALESCE(s.[Year], c.[Year]) = t.[Year]
        AND COALESCE(s.[Month], c.[Month]) = t.[Month]
)
SELECT
    StoreID,
    [Year],
    [Month],
    SurveyVolume,
    TTS,
    DeliveryTxnCount,
    CustIssueDelivery = CASE WHEN DeliveryTxnCount > 0
        THEN 1000.0 * DeliveryComplaints / DeliveryTxnCount ELSE NULL END,
    CustIssueCounter = CASE WHEN CounterTxnCount > 0
        THEN 1000.0 * CounterComplaints / CounterTxnCount ELSE NULL END
FROM joined
WHERE (StoreID = 65 AND [Year] = 2026 AND [Month] = 6)
   OR (StoreID = 253 AND [Year] = 2026 AND [Month] = 5)
ORDER BY StoreID, [Year], [Month];
