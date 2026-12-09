/*****************************************************************************************************************
NAME:    EC_IT143_W5.2_Simpsons_da.sql
PURPOSE: Final Project: My Communities Analysis - Create Answers
         Answers four questions about the Simpsons (Springfield residents and their spending) data set.

DATABASE: Simpsons
TABLES:   Family_Data ([Member_ID], [Name], [First_Name], [Middle_Name], [Last_Name], [Job_Title], [Status],
                       [Hire_Date], [Termination_Date], [Department_Code], [Department], [Manager])
          Planet_Express ([Date], [Description], [Card_Member], [Account], [Amount], [Category])
          FBS_Viza_Costmo ([Status], [Date], [Description], [Debit], [Credit], [Member_Name])

MODIFICATION LOG:
Ver      Date        Author            Description
-----   ----------   ---------------   -------------------------------------------------------------------------
1.0     12/09/2026   David Alier Maguet Alier   1. Built this script for EC_IT143_W5.2

RUNTIME:  Less than 1 second per query

NOTES:    Multi-word column names were imported with underscores (for example Card_Member).
          Method: Answer-Focused Approach. Each answer is built as a view (v_...) and then queried with a SELECT.
          The flat files were imported, so dates and amounts are converted with TRY_CONVERT to be safe.
          Card names are uppercase, so joins compare UPPER() on both sides.
          Questions in this script:
            Q1  Author: David Alier Maguet Alier (Springfield Finance Manager)
            Q2  Author: David Alier Maguet Alier (Springfield Internal Auditor)
            Q3  Author: David Alier Maguet Alier (Operations Director)
            Q4  Author: David Alier Maguet Alier (Springfield Finance Manager) - adapted, see note
******************************************************************************************************************/

USE Simpsons;
GO


/*****************************************************************************************************************
Q1: Which departments have the highest total spending on the Planet Express card?
    I need department from Family_Data, plus category and summed amount from Planet_Express, joined on Name and
    Card Member, so we can find where to control costs.
    Original author: David Alier Maguet Alier
    Stakeholder: Springfield Finance Manager
******************************************************************************************************************/

CREATE OR ALTER VIEW dbo.v_EC_IT143_Q1_dept_planet_express_spend
AS
SELECT   fd.[Department]                                  AS department
       , pe.[Category]                                    AS category
       , COUNT(*)                                         AS transaction_count
       , SUM(TRY_CONVERT(decimal(18,2), pe.[Amount]))     AS total_amount
FROM     dbo.Family_Data     AS fd
         INNER JOIN dbo.Planet_Express AS pe
                 ON UPPER(LTRIM(RTRIM(fd.[Name]))) = UPPER(LTRIM(RTRIM(pe.[Card_Member])))
GROUP BY fd.[Department], pe.[Category];
GO

-- Answer: total by department, highest first (category detail is in the view)
SELECT   department, SUM(total_amount) AS total_amount, SUM(transaction_count) AS transaction_count
FROM     dbo.v_EC_IT143_Q1_dept_planet_express_spend
GROUP BY department
ORDER BY total_amount DESC;
GO

-- Detail by department and category
SELECT   department, category, transaction_count, total_amount
FROM     dbo.v_EC_IT143_Q1_dept_planet_express_spend
ORDER BY department, total_amount DESC;
GO


/*****************************************************************************************************************
Q2: Which terminated employees have Planet Express card transactions dated after their termination date?
    I need name, job title and termination date from Family_Data, plus transaction date, description and amount
    from Planet_Express, so we can investigate possible misuse.
    Original author: David Alier Maguet Alier
    Stakeholder: Springfield Internal Auditor
******************************************************************************************************************/

CREATE OR ALTER VIEW dbo.v_EC_IT143_Q2_post_termination_spend
AS
SELECT   fd.[Name]                                        AS employee_name
       , fd.[Job_Title]                                   AS job_title
       , TRY_CONVERT(date, fd.[Termination_Date])         AS termination_date
       , TRY_CONVERT(date, pe.[Date])                     AS transaction_date
       , pe.[Description]                                 AS description
       , TRY_CONVERT(decimal(18,2), pe.[Amount])          AS amount
FROM     dbo.Family_Data     AS fd
         INNER JOIN dbo.Planet_Express AS pe
                 ON UPPER(LTRIM(RTRIM(fd.[Name]))) = UPPER(LTRIM(RTRIM(pe.[Card_Member])))
WHERE    TRY_CONVERT(date, fd.[Termination_Date]) IS NOT NULL
  AND    TRY_CONVERT(date, pe.[Date]) > TRY_CONVERT(date, fd.[Termination_Date]);
GO

-- Answer
SELECT   employee_name, job_title, termination_date, transaction_date, description, amount
FROM     dbo.v_EC_IT143_Q2_post_termination_spend
ORDER BY employee_name, transaction_date;
GO


/*****************************************************************************************************************
Q3: Which managers have direct reports with the highest total debit spending on the FBS_Viza_Costmo card?
    I need manager and name from Family_Data, plus summed Debit from FBS_Viza_Costmo, joined on Name and
    Member Name, so department heads can review team expenses.
    Original author: David Alier Maguet Alier
    Stakeholder: Operations Director
******************************************************************************************************************/

CREATE OR ALTER VIEW dbo.v_EC_IT143_Q3_manager_report_debit
AS
SELECT   fd.[Manager]                                     AS manager
       , fd.[Name]                                        AS direct_report
       , SUM(TRY_CONVERT(decimal(18,2), fb.[Debit]))      AS total_debit
FROM     dbo.Family_Data      AS fd
         INNER JOIN dbo.FBS_Viza_Costmo AS fb
                 ON UPPER(LTRIM(RTRIM(fd.[Name]))) = UPPER(LTRIM(RTRIM(fb.[Member_Name])))
WHERE    fd.[Manager] IS NOT NULL
GROUP BY fd.[Manager], fd.[Name];
GO

-- Answer: team total per manager, highest first
SELECT   manager
       , COUNT(*)          AS direct_reports_with_spend
       , SUM(total_debit)  AS team_total_debit
FROM     dbo.v_EC_IT143_Q3_manager_report_debit
GROUP BY manager
ORDER BY team_total_debit DESC;
GO

-- Detail: each direct report
SELECT   manager, direct_report, total_debit
FROM     dbo.v_EC_IT143_Q3_manager_report_debit
ORDER BY manager, total_debit DESC;
GO


/*****************************************************************************************************************
Q4: Which employees have the highest total debit spending, and who is spending more than the average employee?
    I need employee name and department from Family_Data and total Debit from FBS_Viza_Costmo so we can flag
    overspending early.
    Original author: David Alier Maguet Alier
    Stakeholder: Springfield Finance Manager
    Note: Adapted from my original question "Which employees exceeded an approved credit limit?". No credit limit
          field exists in any of the three tables, so that version cannot be answered. This version flags
          employees whose total debit is above the average employee total instead.
******************************************************************************************************************/

CREATE OR ALTER VIEW dbo.v_EC_IT143_Q4_employee_debit_flag
AS
WITH per_employee AS
(
    SELECT   fd.[Name]                                    AS employee_name
           , fd.[Department]                              AS department
           , SUM(TRY_CONVERT(decimal(18,2), fb.[Debit]))  AS total_debit
    FROM     dbo.Family_Data      AS fd
             INNER JOIN dbo.FBS_Viza_Costmo AS fb
                     ON UPPER(LTRIM(RTRIM(fd.[Name]))) = UPPER(LTRIM(RTRIM(fb.[Member_Name])))
    GROUP BY fd.[Name], fd.[Department]
)
SELECT   employee_name
       , department
       , total_debit
       , AVG(total_debit) OVER ()                         AS avg_employee_debit
       , CASE WHEN total_debit > AVG(total_debit) OVER () THEN 'Above average' ELSE 'At or below average' END
                                                          AS spend_flag
FROM     per_employee;
GO

-- Answer
SELECT   employee_name, department, total_debit, avg_employee_debit, spend_flag
FROM     dbo.v_EC_IT143_Q4_employee_debit_flag
ORDER BY total_debit DESC;
GO
