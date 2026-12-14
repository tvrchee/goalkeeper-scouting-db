# Architecture & Database Design

This document outlines the design choices, physical optimization, and mathematical redundancy analysis performed during the creation of the database.

---

## 1. Data Dictionary

### 1.1 Entities

| Entity | Description | Attributes | Primary Key |
| :--- | :--- | :--- | :--- |
| **Player** | Generic professional football player | `player_id`, `first_name`, `last_name`, `birth_date`, `nationality` | `player_id` |
| **Goalkeeper** | Specific role of a player | `height`, `weight`, `wingspan`, `build`, `dominant_foot` | `player_id` |
| **Team** | Professional football club | `team_name`, `league`, `country` | `team_name` |
| **FinancialValuation** | Market value of the player (in million euros) | `valuation_id`, `valuation_date`, `value_mln` | `valuation_id` |
| **Game** | Single match played on a specific date (league or cup) | `home_team`, `away_team`, `game_date`, `league` | `home_team`, `away_team`, `game_date` |
| **Report** | Qualitative analysis by a scout | `report_id`, `positioning_score`, `reflexes_score`, `leadership_score`, `distribution_score` | `report_id` |
| **Scout** | Agency scout assigned to matches | `badge_number`, `first_name`, `last_name`, `assigned_country` | `badge_number` |

### 1.2 Relationships

| Relationship | Description | Components | Attributes |
| :--- | :--- | :--- | :--- |
| **Contract** | A player plays for a team for a period | Team, Player | `start_date`, `end_date` |
| **Quotation** | A player is valued on a certain date | Player, FinancialValuation | - |
| **Performance** | Goalkeeper's performance in a match | Game, Goalkeeper | `minutes_played`, `psxg`, `pass_completion_perc`, `goals_conceded`, `high_claims`, `plays_at_home`, `shots_on_target_faced`, `crosses_faced`, `def_actions_outside_box`, `launch_perc` |
| **Evaluation** | A goalkeeper is evaluated in a report | Goalkeeper, Report | - |
| **Drafting** | A scout writes a report | Scout, Report | - |
| **Observation** | A report is based on observing a game | Game, Report | - |

---

## 2. Unexpressible Constraints

* In the **Contract** table, `end_date` must be greater than or equal to `start_date`.
* In the **Report** table, parameters (`positioning_score`, `reflexes_score`, `leadership_score`, `distribution_score`) must be integers between 1 and 10.
* In the **Performance** table:
  * `minutes_played` must be between 0 and 120 (cup games can go to extra time).
  * `goals_conceded` must be a non-negative integer and does not include own goals, since PSxG is computed on shots only.
  * `shots_on_target_faced` must be greater than or equal to `goals_conceded`: without own goals, every goal comes from a shot on target.
  * `pass_completion_perc` and `launch_perc` must be percentages between 0 and 100.
  * The goalkeeper must have a contract with the home or the away team on `game_date` (checked by `TRG_set_plays_at_home`).
* In the **Game** table, `home_team` and `away_team` must be different teams.
* The `value_mln` in **FinancialValuation** must be strictly greater than 0. It is stored with two decimals, because many young goalkeepers are valued under 1 million (0.60 = 600k).
* A player cannot have two valuations on the same date.
* In the **Goalkeeper** table:
  * `height` must be in cm (realistic range: 160-215).
  * `weight` must be in kg (realistic range: 50-110).
  * `dominant_foot` must be either 'R' or 'L'.
  * `build` must be either 'lean' or 'robust'.

---

## 3. Volume Table (5-Year Estimate)

| Concept | Type | Volume |
| :--- | :---: | ---: |
| Player | E | 2,500 |
| Goalkeeper | E | 300 |
| Team | E | 100 |
| FinancialValuation | E | 50,000 |
| Game | E | 10,000 |
| Report | E | 5,000 |
| Scout | E | 20 |
| Contract | R | 7,500 |
| Quotation | R | 50,000 |
| Performance | R | 20,000 |
| Evaluation | R | 5,000 |
| Drafting | R | 5,000 |
| Observation | R | 4,500 |

---

## 4. Entity-Relationship Restructuring

### 4.1 Redundancy Analysis: The `plays_at_home` Attribute
The boolean attribute `plays_at_home` in the `Performance` relation is logically derivable by checking the `Contract` table to see which team the player belonged to on the match date, and comparing it with the `Game` table.

Given the volumes (avg. 3 contracts and 66 performances per goalkeeper), we analyze two standard operations:
* **Op 1:** Extract all home statistics for a goalkeeper (Frequency: 100 times/week).
* **Op 2:** Insert a single new performance post-match (Frequency: 50 times/week).

**With Redundancy (Attribute Kept):**
* **Op 1 (Reads):** 1 (Goalkeeper) + 66 (Performance) = 67 accesses
* **Op 2 (Writes):** 1 (Performance) = 1 access
* **Total Load:** $(67 \times 100) + (1 \times 50) = 6,750$ total accesses.

**Without Redundancy (Attribute Removed):**
* **Op 1 (Reads):** 1 (Goalkeeper) + 3 (Contract) + 66 (Performance) + 66 (Game) = 136 accesses
* **Op 2 (Writes):** 1 (Performance) = 1 access
* **Total Load:** $(136 \times 100) + (1 \times 50) = 13,650$ total accesses.

**Conclusion:** Removing the redundancy doubles the read accesses. Since analytical databases are heavily skewed towards read operations, keeping the `plays_at_home` attribute optimizes global system performance.

The price of the redundancy is keeping it correct. The trigger `TRG_set_plays_at_home` computes the value on every insert in **Performance** from **Contract** and **Game**, so the value sent with the insert is ignored. This moves the Contract reads from Op 1 to Op 2, which runs half as often: Op 2 becomes 3 (Contract) + 1 (Performance) = 4 accesses, and the total load with redundancy becomes $(67 \times 100) + (4 \times 50) = 6,900$ accesses, still about half of 13,650.

### 4.2 Removing Generalizations
The generalization between `Goalkeeper` and `Player` was managed by maintaining both entities with a 1:1 relationship (using an external identifier). This prevents data loss for outfield players and avoids massive NULL sparsity in biometric columns.

---

## 5. Normalization & Physical Design

* **Normalization:** The database satisfies 1NF and 2NF. It is largely in 3NF, with the intentional exception of the `plays_at_home` attribute (kept for performance tuning as justified above).
* **Indexing:** B-TREE secondary indexes were applied to optimize JOINs and WHERE clauses:
  * `Player.birth_date` (Age-based queries)
  * `Report.player_id` (Statistical aggregation)
  * `Contract.end_date` (Expiring contracts)
  * `Performance.game_date` (Filtering by season or by the last 12 months)

  An index on `Performance.player_id` is not needed, because `player_id` is the first column of the primary key. The indexes on `Goalkeeper.height` and `Team.league` were dropped: with 300 and 100 rows (see the Volume Table) a full scan costs about as much as the index lookup.