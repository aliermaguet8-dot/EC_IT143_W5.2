/*****************************************************************************************************************
NAME:    EC_IT143_W5.2_MyFC_da.sql
PURPOSE: Final Project: My Communities Analysis - Create Answers
         Answers four questions about the MyFC (soccer club players) data set.

DATABASE: MyFC
TABLES:   tblPlayerDim (pl_id, l_name, f_name, pl_name, pl_num, t_id, p_id)
          tblPositionDim (p_id, p_code, p_name, p_target)
          tblTeamDim (t_id, t_code)
          tblPlayerFact (as_of_date, pl_id, mtd_salary)

MODIFICATION LOG:
Ver      Date        Author            Description
-----   ----------   ---------------   -------------------------------------------------------------------------
1.0     12/09/2026   David Alier Maguet Alier   1. Built this script for EC_IT143_W5.2

RUNTIME:  Less than 1 second per query

NOTES:    Method: Answer-Focused Approach. Each answer is built as a view (v_...) and then queried with a SELECT.
          Questions in this script:
            Q1  Author: David Alier Maguet Alier (General Manager of the soccer club)
            Q2  Author: David Alier Maguet Alier (Club Finance Director)
            Q3  Author: David Alier Maguet Alier (Player Contracts Manager)
            Q4  Author: David Alier Maguet Alier (Club Owner)
******************************************************************************************************************/

USE MyFC;
GO


/*****************************************************************************************************************
Q1: Which player positions have the highest average monthly salary, and how many players hold each position?
    I need position name from tblPositionDim, player count from tblPlayerDim, and average mtd_salary from
    tblPlayerFact so we can compare pay across roles.
    Original author: David Alier Maguet Alier
    Stakeholder: General Manager of the soccer club
******************************************************************************************************************/

CREATE OR ALTER VIEW dbo.v_EC_IT143_Q1_position_avg_salary
AS
SELECT   pos.p_name                    AS position_name
       , COUNT(DISTINCT pl.pl_id)      AS player_count
       , AVG(f.mtd_salary)             AS avg_monthly_salary
FROM     dbo.tblPlayerDim    AS pl
         INNER JOIN dbo.tblPositionDim AS pos ON pos.p_id = pl.p_id
         INNER JOIN dbo.tblPlayerFact  AS f   ON f.pl_id  = pl.pl_id
GROUP BY pos.p_name;
GO

-- Answer
SELECT   position_name, player_count, avg_monthly_salary
FROM     dbo.v_EC_IT143_Q1_position_avg_salary
ORDER BY avg_monthly_salary DESC;
GO


/*****************************************************************************************************************
Q2: Which teams have the highest total salary spend for the most recent as_of_date?
    I need team code from tblTeamDim, number of players from tblPlayerDim, and summed mtd_salary from
    tblPlayerFact so we can compare team payroll budgets.
    Original author: David Alier Maguet Alier
    Stakeholder: Club Finance Director
******************************************************************************************************************/

CREATE OR ALTER VIEW dbo.v_EC_IT143_Q2_team_payroll_latest
AS
SELECT   t.t_code                      AS team_code
       , f.as_of_date                  AS as_of_date
       , COUNT(DISTINCT pl.pl_id)      AS player_count
       , SUM(f.mtd_salary)             AS total_salary
FROM     dbo.tblPlayerDim    AS pl
         INNER JOIN dbo.tblTeamDim    AS t ON t.t_id   = pl.t_id
         INNER JOIN dbo.tblPlayerFact AS f ON f.pl_id  = pl.pl_id
WHERE    f.as_of_date = (SELECT MAX(as_of_date) FROM dbo.tblPlayerFact)
GROUP BY t.t_code, f.as_of_date;
GO

-- Answer
SELECT   team_code, as_of_date, player_count, total_salary
FROM     dbo.v_EC_IT143_Q2_team_payroll_latest
ORDER BY total_salary DESC;
GO


/*****************************************************************************************************************
Q3: Which players earn more than the average salary of their own position?
    I need player name and jersey number from tblPlayerDim, position name from tblPositionDim, team code from
    tblTeamDim, and mtd_salary from tblPlayerFact so we can spot pay outliers within each role.
    Original author: David Alier Maguet Alier
    Stakeholder: Player Contracts Manager
    Note: Uses the most recent as_of_date so each player is compared once, on the same month.
******************************************************************************************************************/

CREATE OR ALTER VIEW dbo.v_EC_IT143_Q3_player_vs_position_avg
AS
WITH latest AS
(
    SELECT   pl.pl_name, pl.pl_num, pos.p_id, pos.p_name, t.t_code, f.mtd_salary
           , AVG(f.mtd_salary) OVER (PARTITION BY pos.p_id) AS position_avg_salary
    FROM     dbo.tblPlayerDim    AS pl
             INNER JOIN dbo.tblPositionDim AS pos ON pos.p_id = pl.p_id
             INNER JOIN dbo.tblTeamDim     AS t   ON t.t_id   = pl.t_id
             INNER JOIN dbo.tblPlayerFact  AS f   ON f.pl_id  = pl.pl_id
    WHERE    f.as_of_date = (SELECT MAX(as_of_date) FROM dbo.tblPlayerFact)
)
SELECT   pl_name              AS player_name
       , pl_num               AS jersey_number
       , p_name               AS position_name
       , t_code               AS team_code
       , mtd_salary           AS monthly_salary
       , position_avg_salary  AS position_avg_salary
FROM     latest
WHERE    mtd_salary > position_avg_salary;
GO

-- Answer
SELECT   player_name, jersey_number, position_name, team_code, monthly_salary, position_avg_salary
FROM     dbo.v_EC_IT143_Q3_player_vs_position_avg
ORDER BY position_name, monthly_salary DESC;
GO


/*****************************************************************************************************************
Q4: How has total monthly salary changed over time for each team?
    I need team code from tblTeamDim, as_of_date and summed mtd_salary from tblPlayerFact, joined through
    tblPlayerDim, so we can see payroll trends and plan next season's budget.
    Original author: David Alier Maguet Alier
    Stakeholder: Club Owner
******************************************************************************************************************/

CREATE OR ALTER VIEW dbo.v_EC_IT143_Q4_team_salary_trend
AS
WITH monthly AS
(
    SELECT   t.t_code          AS team_code
           , f.as_of_date      AS as_of_date
           , SUM(f.mtd_salary) AS total_salary
    FROM     dbo.tblPlayerDim    AS pl
             INNER JOIN dbo.tblTeamDim    AS t ON t.t_id  = pl.t_id
             INNER JOIN dbo.tblPlayerFact AS f ON f.pl_id = pl.pl_id
    GROUP BY t.t_code, f.as_of_date
)
SELECT   team_code
       , as_of_date
       , total_salary
       , total_salary - LAG(total_salary) OVER (PARTITION BY team_code ORDER BY as_of_date) AS change_from_prior_month
FROM     monthly;
GO

-- Answer
SELECT   team_code, as_of_date, total_salary, change_from_prior_month
FROM     dbo.v_EC_IT143_Q4_team_salary_trend
ORDER BY team_code, as_of_date;
GO
