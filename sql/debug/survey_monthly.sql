-- survey_monthly CTE only — debug Step 2.2 (read-only)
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
    WHERE Question_ID = @SatisfactionQuestionID
      AND PrintStore < 500
    GROUP BY PrintStore, YEAR(PrintDate), MONTH(PrintDate)
)
SELECT * FROM survey_monthly
WHERE StoreID = 107 AND [Year] = 2026 AND [Month] = 6;
