USE Goalkeepers_Statistics;

-- 1. Season summary for each goalkeeper, with rates per 90 minutes
-- Seasons run from July to June, so a game in March 2026 belongs to 2025/26.
-- team_name comes from plays_at_home: a keeper who moves in January gets one row per club.
CREATE OR REPLACE VIEW VW_gk_season_stats AS
SELECT p.player_id, p.first_name, p.last_name,
       CASE WHEN MONTH(pr.game_date) >= 7
            THEN CONCAT(YEAR(pr.game_date), '/', RIGHT(YEAR(pr.game_date) + 1, 2))
            ELSE CONCAT(YEAR(pr.game_date) - 1, '/', RIGHT(YEAR(pr.game_date), 2))
       END AS season,
       CASE WHEN pr.plays_at_home THEN pr.home_team ELSE pr.away_team END AS team_name,
       count(*) AS games,
       sum(pr.minutes_played) AS minutes_played,
       sum(pr.goals_conceded) AS goals_conceded,
       sum(pr.psxg) AS psxg,
       round(sum(pr.psxg - pr.goals_conceded) / NULLIF(sum(pr.minutes_played), 0) * 90, 2) AS psxg_differential_p90,
       round((sum(pr.shots_on_target_faced) - sum(pr.goals_conceded)) / NULLIF(sum(pr.shots_on_target_faced), 0) * 100, 1) AS save_perc,
       round(sum(pr.psxg) / NULLIF(sum(pr.shots_on_target_faced), 0), 2) AS psxg_per_shot,
       round(sum(pr.high_claims) / NULLIF(sum(pr.crosses_faced), 0) * 100, 1) AS cross_stop_perc,
       round(sum(pr.def_actions_outside_box) / NULLIF(sum(pr.minutes_played), 0) * 90, 2) AS def_actions_outside_box_p90,
       round(avg(pr.launch_perc), 1) AS avg_launch_perc,
       round(avg(pr.pass_completion_perc), 1) AS avg_pass_completion,
       -- same rule as FBref: a clean sheet counts only if the keeper played the whole game
       sum(CASE WHEN pr.goals_conceded = 0 AND pr.minutes_played >= 90 THEN 1 ELSE 0 END) AS clean_sheets
FROM Player p
JOIN Performance pr ON p.player_id = pr.player_id
GROUP BY p.player_id, p.first_name, p.last_name, season, team_name;

-- 2. Contract and market situation of each goalkeeper at the date of the last game loaded
-- current_team is the contract signed last among those still running, so a keeper on loan shows the loan club.
-- contract_end is the last end_date on file, the day the keeper can leave for free (for a loan, the parent club's).
CREATE OR REPLACE VIEW VW_gk_contract_status AS
SELECT p.player_id, p.first_name, p.last_name,
       TIMESTAMPDIFF(YEAR, p.birth_date, rd.ref_date) AS age,
       c.team_name AS current_team,
       (SELECT max(end_date) FROM Contract WHERE player_id = p.player_id) AS contract_end,
       TIMESTAMPDIFF(MONTH, rd.ref_date, (SELECT max(end_date) FROM Contract WHERE player_id = p.player_id)) AS months_left,
       fv.value_mln AS current_value
FROM Player p
JOIN Goalkeeper g ON p.player_id = g.player_id
CROSS JOIN (SELECT max(game_date) AS ref_date FROM Game) rd
LEFT JOIN Contract c ON p.player_id = c.player_id
AND c.start_date = (SELECT max(start_date) FROM Contract
                    WHERE player_id = p.player_id AND rd.ref_date BETWEEN start_date AND end_date)
LEFT JOIN FinancialValuation fv ON p.player_id = fv.player_id
AND fv.valuation_date = (SELECT max(valuation_date) FROM FinancialValuation WHERE player_id = p.player_id);

-- 3. Scout reports summed up per goalkeeper
-- scouts counts different badge numbers: four reports from one scout are still one opinion
CREATE OR REPLACE VIEW VW_gk_scout_reports AS
SELECT p.player_id, p.first_name, p.last_name,
       count(*) AS reports,
       count(DISTINCT r.badge_number) AS scouts,
       round(avg(r.positioning_score), 1) AS avg_positioning,
       round(avg(r.reflexes_score), 1) AS avg_reflexes,
       round(avg(r.leadership_score), 1) AS avg_leadership,
       round(avg(r.distribution_score), 1) AS avg_distribution,
       max(r.game_date) AS last_observed
FROM Player p
JOIN Report r ON p.player_id = r.player_id
GROUP BY p.player_id, p.first_name, p.last_name;
