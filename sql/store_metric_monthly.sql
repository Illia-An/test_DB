-- store_metric_monthly.sql
-- Aggregates McWeb_Survey, tbl_Complaint, and TRHE transactions to store x year x month.
-- Replace placeholder constants (Question_ID, ComplaintType filters, table name) per db_schema.md.

-- TODO: confirm transaction table name with DBA (columns TRHE_* documented in db_schema.md)
DECLARE @SatisfactionQuestionID INT = 1;  -- TBD: stakeholder confirms Question_ID for 5% score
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
    WHERE Question_ID = @SatisfactionQuestionID
      AND PrintStore < 500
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
      -- AP: QSC_Index0 in (-1, 0); spot-check 2.1 has no QSC filter (stakeholder TBD)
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
    [5Percent],
    SurveyVolume,
    TTS,
    CASE WHEN DeliveryTxnCount > 0
        THEN 1000.0 * DeliveryComplaints / DeliveryTxnCount
        ELSE NULL END AS CustIssueDelivery,
    CASE WHEN CounterTxnCount > 0
        THEN 1000.0 * CounterComplaints / CounterTxnCount
        ELSE NULL END AS CustIssueCounter
FROM joined
WHERE StoreID IS NOT NULL
ORDER BY StoreID, [Year], [Month];
