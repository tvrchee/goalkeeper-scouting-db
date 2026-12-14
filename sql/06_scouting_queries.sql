USE Goalkeepers_Statistics;

-- The minimum of 450' used below is half of the ten league games loaded per club and season.

-- 1. Shot-stopping ranking, season 2025/26
-- save_perc alone rewards keepers who face easy shots: psxg_per_shot shows how hard the shots were
SELECT first_name, last_name, team_name, minutes_played, psxg_differential_p90, save_perc, psxg_per_shot
FROM VW_gk_season_stats
WHERE season = '2025/26' AND minutes_played >= 450
ORDER BY psxg_differential_p90 DESC, save_perc DESC;

-- 2. Home and away split
-- This is the read that justifies keeping plays_at_home in Performance (docs/ARCHITECTURE.md, 4.1).
-- Ten games per venue is a small sample: a big gap is a reason to watch more games, not a verdict.
SELECT p.first_name, p.last_name,
       CASE WHEN pr.plays_at_home THEN 'home' ELSE 'away' END AS venue,
       count(*) AS games,
       round(sum(pr.psxg - pr.goals_conceded) / NULLIF(sum(pr.minutes_played), 0) * 90, 2) AS psxg_differential_p90,
       round(sum(pr.shots_on_target_faced) / NULLIF(sum(pr.minutes_played), 0) * 90, 1) AS shots_on_target_faced_p90
FROM Player p
JOIN Performance pr ON p.player_id = pr.player_id
GROUP BY p.player_id, p.first_name, p.last_name, venue
HAVING sum(pr.minutes_played) >= 450
ORDER BY p.last_name, venue;

-- 3. Keepers for a team that builds from the back and defends with a high line
-- Pass completion depends on style: whoever kicks long a lot will always complete fewer passes,
-- so launch_perc is filtered first and pass completion is compared only among short passers
SELECT s.first_name, s.last_name, s.team_name, s.avg_launch_perc, s.avg_pass_completion,
       s.def_actions_outside_box_p90, sr.avg_distribution
FROM VW_gk_season_stats s
LEFT JOIN VW_gk_scout_reports sr ON s.player_id = sr.player_id
WHERE s.season = '2025/26' AND s.minutes_played >= 450
AND s.avg_launch_perc < 30 AND s.avg_pass_completion >= 80
AND s.def_actions_outside_box_p90 >= 1
ORDER BY s.def_actions_outside_box_p90 DESC;

-- 4. Where scouts and numbers disagree
-- High reflexes scores with a negative PSxG - GA (or the opposite) mean the keeper needs another live viewing
WITH comparison AS (
    SELECT sr.first_name, sr.last_name, sr.reports, sr.scouts, sr.avg_reflexes, s.psxg_differential_p90,
           CASE WHEN sr.avg_reflexes >= 7.5 AND s.psxg_differential_p90 < 0 THEN 'scouts higher than numbers'
                WHEN sr.avg_reflexes <= 6.5 AND s.psxg_differential_p90 > 0.1 THEN 'numbers higher than scouts'
           END AS gap
    FROM VW_gk_scout_reports sr
    JOIN VW_gk_season_stats s ON sr.player_id = s.player_id
    WHERE s.season = '2025/26' AND s.minutes_played >= 450
)
SELECT first_name, last_name, reports, scouts, avg_reflexes, psxg_differential_p90, gap
FROM comparison
WHERE gap IS NOT NULL
ORDER BY gap, last_name;

-- 5. Shortlist for a new starter: budget 15 mln, 26 or younger, positive PSxG - GA over both seasons
-- Sorted by contract_end first: a keeper close to the end of the contract usually costs less than the market value
SELECT cs.first_name, cs.last_name, cs.age, cs.current_team, cs.contract_end, cs.current_value,
       sum(pr.minutes_played) AS total_minutes,
       round(sum(pr.psxg - pr.goals_conceded) / NULLIF(sum(pr.minutes_played), 0) * 90, 2) AS psxg_differential_p90
FROM VW_gk_contract_status cs
JOIN Performance pr ON cs.player_id = pr.player_id
WHERE cs.age <= 26 AND cs.current_value <= 15
GROUP BY cs.player_id, cs.first_name, cs.last_name, cs.age, cs.current_team, cs.contract_end, cs.current_value
HAVING total_minutes >= 900 AND psxg_differential_p90 > 0
ORDER BY cs.contract_end ASC, psxg_differential_p90 DESC, cs.current_value ASC;
