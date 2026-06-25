-- spot_check_store107_2026_06.sql — Step 2.1 (read-only)
-- Golden row: StoreID=107, Year=2026, Month=6
-- F5 checklist before each batch.

-- Survey (Question_ID = 1 per db_schema / store_metric_monthly.sql)
SELECT COUNT(*) AS SurveyVolume,
       SUM(CASE WHEN Answer_Value = 5 THEN 1 ELSE 0 END) AS TopBox
FROM McWeb_Survey
WHERE PrintStore = 107 AND Question_ID = 1
  AND YEAR(PrintDate) = 2026 AND MONTH(PrintDate) = 6;

-- Complaints (no QSC filter — spot-check per METHODIC)
SELECT
  SUM(CASE WHEN ComplaintType LIKE '%Delivery%' THEN 1 ELSE 0 END) AS DeliveryComplaints,
  SUM(CASE WHEN ComplaintType NOT LIKE '%Delivery%' OR ComplaintType IS NULL THEN 1 ELSE 0 END) AS CounterComplaints
FROM tbl_Complaint
WHERE StoreIndex = 107
  AND YEAR(ComplaintDate) = 2026 AND MONTH(ComplaintDate) = 6;

-- Transactions (AP: dbo.AABO_TransH)
SELECT
  AVG(CAST(TRHE_StoredTime AS FLOAT)) AS TTS,
  SUM(CASE WHEN TRHE_SalesType IN (2, 3) THEN TRHE_Transaction ELSE 0 END) AS DeliveryTxnCount,
  SUM(CASE WHEN TRHE_SalesType NOT IN (2, 3) OR TRHE_SalesType IS NULL THEN TRHE_Transaction ELSE 0 END) AS CounterTxnCount
FROM dbo.AABO_TransH
WHERE StoreID = 107
  AND YEAR(sale_Date) = 2026 AND MONTH(sale_Date) = 6;
