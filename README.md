# Advanced Statistics DataBase for Goalkeepers

A MySQL database for scouting goalkeepers in the top 5 European leagues. Match statistics, scout reports, contracts and market values sit in the same schema, so a question like "which keepers aged 23 or younger concede fewer goals than their PSxG and are valued at 10 million or less?" is a single `CALL`.

**Author:** Francesco Turchetto

---

## What Is Stored

Every goalkeeper is a `Player` with a 1:1 `Goalkeeper` row for height, weight, wingspan, build and stronger foot. For each game played, `Performance` has minutes, PSxG, goals conceded (own goals excluded), shots on target faced, crosses faced and claimed, defensive actions outside the box, pass completion and the share of long passes (`launch_perc`). They follow FBref's definitions, so real numbers can be loaded from its goalkeeping and passing tables. Rates such as save % or cross stop % are not stored: the views compute them from the counts.

Scouts write a `Report` after watching a game, with four scores from 1 to 10 (positioning, reflexes, leadership, distribution). `Contract` keeps the club history, loans included, and `FinancialValuation` the market value over time.

---

## Database Architecture

The schema favors reads, since most of the work is analysis. The redundancy analysis and the normalization steps are in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

### 1. Initial Conceptual E-R Schema
<p align="center">
  <img src="docs/conceptual_schema.png" alt="Conceptual E-R Schema" width="800">
</p>

### 2. Restructured E-R Schema (Post-Optimization & Generalization Removal)
<p align="center">
  <img src="docs/restructured_schema.png" alt="Restructured E-R Schema" width="800">
</p>

### 3. Logical Relational Schema
The image does not show yet the four columns added later to `Performance` (`shots_on_target_faced`, `crosses_faced`, `def_actions_outside_box`, `launch_perc`). `sql/01_schema.sql` is the reference.

<p align="center">
  <img src="docs/logical_schema.png" alt="Logical Relational Schema" width="800">
</p>

---

## Setup

You need MySQL 8.0.16+ or MariaDB 10.2+. Older versions accept the `CHECK` constraints without enforcing them, and the procedures use CTEs. Tested on MySQL 8.0.46 and MariaDB 10.11.14.

Build the database and load the data:

```bash
cat sql/01_schema.sql sql/02_procedures.sql sql/03_triggers.sql sql/04_seed_data.sql sql/05_views.sql | mysql -u root -p
```

Then run the scouting queries:

```bash
mysql -u root -p -t < sql/06_scouting_queries.sql
```

The scripts, in the order they run:

1. `01_schema.sql` drops and recreates the `Goalkeepers_Statistics` database with tables, constraints and indexes, so the sequence can be run again at any time.
2. `02_procedures.sql` has the four scouting procedures.
3. `03_triggers.sql` has the two triggers on `Performance`.
4. `04_seed_data.sql` loads the sample data in a single transaction.
5. `05_views.sql` creates three views.
6. `06_scouting_queries.sql` has five queries built on the views.

The triggers go in before the data because `TRG_set_plays_at_home` fills in `plays_at_home` for every row of `Performance`.

---

## Sample Data

Clubs and competitions are real: six clubs per league, plus Bayer Leverkusen as the parent club of a keeper out on loan. The 16 goalkeepers, the 5 scouts and every number are invented, within the ranges seen for top 5 league keepers (save % between 63 and 78 over a full season, PSxG per shot on target around 0.30). The data covers 2024/25 and 2025/26, ten league games per club and season, plus one Coppa Italia game that went to extra time.

The last game is on 10 May 2026. Procedures and views take that date as "today" (`max(game_date)`) instead of `CURDATE()`, so the results below are the same whenever the scripts are run.

A few keepers are there to check that the procedures handle awkward cases:

- Gabriele Tessaro (21) has the best PSxG - GA per 90 in the database, on 237 minutes. The 900-minute threshold keeps Tessaro out of the youth list.
- Jon Aranburu's contract ends in June 2026, but the renewal is already signed. Jonas Wehrle's loan at Mainz ends the same day, and Leverkusen holds the contract until 2028. Neither shows up as expiring.
- Marc Vidaller moved from Villarreal to Como in the summer of 2025, so the market value history changes club halfway.
- Romain Delpech has had no club since June 2025.

---

## What It Answers

`CALL SP_undervalued_youth(10, 23);` lists keepers aged 23 or younger, valued at 10 million or less, with at least 900 minutes and a positive PSxG - GA per 90:

```
+------------+-----------+------------+---------------+-----------------------+---------------+
| first_name | last_name | birth_date | total_minutes | psxg_differential_p90 | current_value |
+------------+-----------+------------+---------------+-----------------------+---------------+
| Tommaso    | Ferrandi  | 2002-11-20 |          1800 |                  0.25 |          4.50 |
| Marc       | Vidaller  | 2002-08-14 |          1800 |                  0.09 |          9.00 |
| Jonas      | Wehrle    | 2004-05-29 |          1800 |                  0.07 |          3.00 |
+------------+-----------+------------+---------------+-----------------------+---------------+
```

`CALL SP_expiring_contracts(28);` lists keepers aged 28 or younger whose contract ends by the end of the current season (30 June 2026 here) and who have not signed anything that runs longer:

```
+------------+-----------+------------+-----------+------------+---------------+-----------------------+
| first_name | last_name | birth_date | team_name | end_date   | total_minutes | psxg_differential_p90 |
+------------+-----------+------------+-----------+------------+---------------+-----------------------+
| Yanis      | Kerbouche | 1999-03-03 | Lens      | 2026-06-30 |          1800 |                  0.29 |
| Tommaso    | Ferrandi  | 2002-11-20 | Udinese   | 2026-06-30 |          1800 |                  0.25 |
+------------+-----------+------------+-----------+------------+---------------+-----------------------+
```

`CALL SP_tall_robust_good_distribution();` returns keepers who are 190 cm or taller with a robust build, a scout distribution average above 7 and a pass completion above 80% over the last 12 months (Zubeldia and Hollerbach). `CALL SP_market_value_history(4);` returns every valuation of one keeper with the club at that date.

`VW_gk_season_stats` has one row per keeper, season and club, with PSxG - GA per 90, save %, PSxG per shot, cross stop %, actions outside the box per 90, launch %, pass completion and clean sheets. `VW_gk_contract_status` gives age, current club, contract end, months left and the latest market value. `VW_gk_scout_reports` averages the scout scores and counts how many reports and how many different scouts there are for each keeper.

`sql/06_scouting_queries.sql` uses the views for five questions: a shot-stopping ranking for 2025/26, home and away splits (the read that `plays_at_home` was kept for), keepers suited to a team that builds from the back with a high line, keepers on whom scouts and numbers disagree, and a shortlist for a new starter on a 15 million budget. The fourth one returns:

```
+------------+------------+---------+--------+--------------+-----------------------+----------------------------+
| first_name | last_name  | reports | scouts | avg_reflexes | psxg_differential_p90 | gap                        |
+------------+------------+---------+--------+--------------+-----------------------+----------------------------+
| Yanis      | Kerbouche  |       3 |      2 |          6.0 |                  0.30 | numbers higher than scouts |
| Lukas      | Brenninger |       3 |      1 |          9.7 |                 -0.19 | scouts higher than numbers |
+------------+------------+---------+--------+--------------+-----------------------+----------------------------+
```

---

## Known Limits

- Only ten league games per club and season are loaded, so per-90 numbers still move a lot from one game to the next. The thresholds in the queries (450' in a season, 900' overall) fit this sample; with full seasons they should be higher.
- A loan is stored as a second contract with the loan club. If a keeper on loan plays against the parent club, `TRG_set_plays_at_home` finds a contract with both teams and takes the home one.
- `Report` has no date of its own. A report is dated by the game it refers to, so reports not linked to a game are left out of the "last 12 months" filter.
- `TRG_set_plays_at_home` runs on INSERT only: an UPDATE that changes the teams of a performance does not recompute the flag.
