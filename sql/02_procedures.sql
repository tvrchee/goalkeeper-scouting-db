USE Goalkeepers_Statistics;

-- All procedures measure time from the last game in the database (max game_date) and not from CURDATE():
-- the results depend on the data loaded, not on the day the script is run.

-- 1. Identify undervalued young prospects
DROP PROCEDURE IF EXISTS SP_undervalued_youth;
DELIMITER $$
CREATE PROCEDURE SP_undervalued_youth(IN upbound_MLN decimal(6,2), IN upbound_age INT)
BEGIN
    DECLARE ref_date date;
    SELECT max(game_date) INTO ref_date FROM Game;

    -- PSxG - GA is weighted by minutes (per 90) and needs at least 900' (ten full games):
    -- with fewer minutes one good afternoon is enough to top the list
    SELECT p.first_name, p.last_name, p.birth_date, sum(pr.minutes_played) AS total_minutes,
           round(sum(pr.psxg - pr.goals_conceded) / NULLIF(sum(pr.minutes_played), 0) * 90, 2) AS psxg_differential_p90,
           fv.value_mln AS current_value
    FROM Player p
    JOIN Goalkeeper g ON p.player_id = g.player_id
    JOIN Performance pr ON pr.player_id = g.player_id
    JOIN FinancialValuation fv ON p.player_id = fv.player_id
    WHERE TIMESTAMPDIFF(YEAR, p.birth_date, ref_date) <= upbound_age
    AND fv.value_mln <= upbound_MLN
    AND fv.valuation_date = (SELECT max(valuation_date) FROM FinancialValuation WHERE player_id = p.player_id)
    GROUP BY p.player_id, p.first_name, p.last_name, p.birth_date, fv.value_mln
    HAVING total_minutes >= 900 AND psxg_differential_p90 > 0
    ORDER BY psxg_differential_p90 DESC, current_value ASC;
END $$
DELIMITER ;

-- 2. Identify tall, robust goalkeepers with excellent distribution skills
DROP PROCEDURE IF EXISTS SP_tall_robust_good_distribution;
DELIMITER $$
CREATE PROCEDURE SP_tall_robust_good_distribution()
BEGIN
    DECLARE ref_date date;
    SELECT max(game_date) INTO ref_date FROM Game;

    -- Reports and games are averaged separately and joined afterwards: joining Report and Performance
    -- directly on player_id returns every game paired with every report of the same keeper
    WITH report_avg AS (
        SELECT player_id, round(avg(distribution_score), 1) AS avg_distribution
        FROM Report
        WHERE game_date >= DATE_SUB(ref_date, INTERVAL 1 YEAR)
        GROUP BY player_id
    ),
    performance_avg AS (
        SELECT player_id, round(avg(pass_completion_perc), 1) AS avg_pass_completion
        FROM Performance
        WHERE game_date >= DATE_SUB(ref_date, INTERVAL 1 YEAR)
        GROUP BY player_id
    )
    SELECT p.first_name, p.last_name, g.height, ra.avg_distribution, pa.avg_pass_completion
    FROM Player p
    JOIN Goalkeeper g ON p.player_id = g.player_id
    JOIN report_avg ra ON g.player_id = ra.player_id
    JOIN performance_avg pa ON g.player_id = pa.player_id
    WHERE g.height >= 190 AND g.build = 'robust'
    AND ra.avg_distribution > 7 AND pa.avg_pass_completion > 80
    ORDER BY ra.avg_distribution DESC, pa.avg_pass_completion DESC;
END $$
DELIMITER ;

-- 3. Identify high-performing young goalkeepers whose contract ends this season
DROP PROCEDURE IF EXISTS SP_expiring_contracts;
DELIMITER $$
CREATE PROCEDURE SP_expiring_contracts(IN upbound_age INTEGER)
BEGIN
    DECLARE ref_date date;
    DECLARE season_end date;
    SELECT max(game_date) INTO ref_date FROM Game;

    -- In the top 5 leagues contracts end on 30 June, so the window runs to the end of the current season.
    -- A fixed "next 6 months" window started in December stops in mid-June and misses almost all of them.
    SET season_end = CASE WHEN MONTH(ref_date) <= 6
                          THEN CONCAT(YEAR(ref_date), '-06-30')
                          ELSE CONCAT(YEAR(ref_date) + 1, '-06-30')
                     END;

    SELECT p.first_name, p.last_name, p.birth_date, c.team_name, c.end_date, sum(pr.minutes_played) AS total_minutes,
           round(sum(pr.psxg - pr.goals_conceded) / NULLIF(sum(pr.minutes_played), 0) * 90, 2) AS psxg_differential_p90
    FROM Player p
    JOIN Contract c ON p.player_id = c.player_id
    JOIN Goalkeeper g ON p.player_id = g.player_id
    JOIN Performance pr ON g.player_id = pr.player_id
    WHERE c.end_date BETWEEN ref_date AND season_end
    AND TIMESTAMPDIFF(YEAR, p.birth_date, ref_date) <= upbound_age
    -- Skip keepers with another contract that runs longer: a renewal already signed,
    -- or a loan whose parent club still holds the player
    AND NOT EXISTS (SELECT * FROM Contract c2 WHERE c2.player_id = c.player_id AND c2.end_date > c.end_date)
    GROUP BY p.player_id, p.first_name, p.last_name, p.birth_date, c.team_name, c.end_date
    HAVING total_minutes >= 900 AND psxg_differential_p90 > 0
    ORDER BY c.end_date ASC, psxg_differential_p90 DESC;
END $$
DELIMITER ;

-- 4. Track historical market value for a specific goalkeeper
DROP PROCEDURE IF EXISTS SP_market_value_history;
DELIMITER $$
CREATE PROCEDURE SP_market_value_history(IN target_player_id INTEGER)
BEGIN
    -- When two contracts cover the valuation date (a loan, or one contract ending the day the next starts)
    -- only the one signed last is joined, so each valuation appears once with the club the keeper played for
    SELECT p.first_name, p.last_name, c.team_name, fv.value_mln, fv.valuation_date
    FROM Player p
    JOIN FinancialValuation fv ON p.player_id = fv.player_id
    LEFT JOIN Contract c ON p.player_id = c.player_id
    AND c.start_date = (SELECT max(start_date) FROM Contract
                        WHERE player_id = p.player_id AND fv.valuation_date BETWEEN start_date AND end_date)
    WHERE p.player_id = target_player_id
    ORDER BY fv.valuation_date ASC;
END $$
DELIMITER ;
