USE Goalkeepers_Statistics;

-- 1. Identify undervalued young prospects
DELIMITER $$
CREATE PROCEDURE SP_undervalued_youth(IN upbound_MLN INT, IN upbound_age INT)
BEGIN
    SELECT p.first_name, p.last_name, p.birth_date, avg(pr.psxg - pr.goals_conceded) AS psxg_differential, fv.value_mln AS current_value
    FROM Player p 
    JOIN Goalkeeper g ON p.player_id = g.player_id
    JOIN Performance pr ON pr.player_id = g.player_id
    JOIN FinancialValuation fv ON p.player_id = fv.player_id
    WHERE TIMESTAMPDIFF(YEAR, p.birth_date, CURDATE()) <= upbound_age 
    AND fv.valuation_date = (SELECT max(valuation_date) FROM FinancialValuation WHERE player_id = p.player_id)
    GROUP BY p.first_name, p.last_name, p.birth_date, fv.value_mln
    HAVING psxg_differential > 0 AND fv.value_mln <= upbound_MLN
    ORDER BY psxg_differential DESC, current_value ASC;
END $$
DELIMITER ;

-- 2. Identify tall, robust goalkeepers with excellent distribution skills
DELIMITER $$
CREATE PROCEDURE SP_tall_robust_good_distribution()
BEGIN
    SELECT p.first_name, p.last_name, g.height, avg(r.distribution_score) AS avg_distribution, avg(pr.pass_completion_perc) AS avg_pass_completion
    FROM Player p 
    JOIN Goalkeeper g ON p.player_id = g.player_id
    JOIN Performance pr ON g.player_id = pr.player_id
    JOIN Report r ON g.player_id = r.player_id
    WHERE g.height >= 190 AND g.build = 'robust' AND r.game_date >= DATE_SUB(CURDATE(), INTERVAL 1 YEAR)
    GROUP BY p.first_name, p.last_name, g.height
    HAVING avg_distribution > 7 AND avg_pass_completion > 80
    ORDER BY avg_distribution DESC, avg_pass_completion DESC;
END $$
DELIMITER ;

-- 3. Identify high-performing young goalkeepers with contracts expiring within 6 months
DELIMITER $$
CREATE PROCEDURE SP_expiring_contracts(IN upbound_age INTEGER)
BEGIN
    SELECT p.first_name, p.last_name, p.birth_date, c.team_name, c.end_date, avg(pr.psxg - pr.goals_conceded) AS psxg_differential
    FROM Player p 
    JOIN Contract c ON p.player_id = c.player_id
    JOIN Goalkeeper g ON p.player_id = g.player_id
    JOIN Performance pr ON g.player_id = pr.player_id
    WHERE c.end_date BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 6 MONTH)
    AND TIMESTAMPDIFF(YEAR, p.birth_date, CURDATE()) <= upbound_age
    GROUP BY p.first_name, p.last_name, p.birth_date, c.team_name, c.end_date
    HAVING psxg_differential > 0
    ORDER BY c.end_date ASC;
END $$
DELIMITER ;

-- 4. Track historical market value for a specific goalkeeper
DELIMITER $$
CREATE PROCEDURE SP_market_value_history(IN target_player_id INTEGER)
BEGIN
    SELECT p.first_name, p.last_name, c.team_name, fv.value_mln, fv.valuation_date
    FROM Player p 
    JOIN FinancialValuation fv ON p.player_id = fv.player_id
    LEFT JOIN Contract c ON p.player_id = c.player_id
    AND fv.valuation_date BETWEEN c.start_date AND c.end_date
    WHERE p.player_id = target_player_id
    ORDER BY fv.valuation_date ASC;
END $$
DELIMITER ;