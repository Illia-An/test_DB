-- verify_tables.sql — read-only access check (Step 1.1)
-- F5 checklist: correct server/database, no DML/DDL, Results only in Messages.

SELECT TOP 5 * FROM McWeb_Survey;

SELECT TOP 5 * FROM tbl_Complaint;

SELECT TOP 5 * FROM dbo.AABO_TransH;
