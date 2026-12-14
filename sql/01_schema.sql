-- Drops and rebuilds the database, so the whole sql/ folder can be run again from the start
DROP DATABASE IF EXISTS Goalkeepers_Statistics;
CREATE DATABASE Goalkeepers_Statistics CHARACTER SET utf8mb4;
USE Goalkeepers_Statistics;

CREATE TABLE Player (
    player_id integer PRIMARY KEY AUTO_INCREMENT,
    first_name varchar(50) NOT NULL,
    last_name varchar(50) NOT NULL,
    birth_date date NOT NULL,
    nationality varchar(50)
);

CREATE TABLE Goalkeeper (
    player_id integer PRIMARY KEY,
    height integer,
    weight integer,
    wingspan integer,
    build varchar(6),
    dominant_foot char(1),
    CONSTRAINT FK_Goalkeeper_Player FOREIGN KEY (player_id) REFERENCES Player(player_id) ON DELETE CASCADE,
    CONSTRAINT CHK_height CHECK (height BETWEEN 160 AND 215),
    CONSTRAINT CHK_weight CHECK (weight BETWEEN 50 AND 110),
    CONSTRAINT CHK_wingspan CHECK (wingspan BETWEEN 160 AND 230),
    CONSTRAINT CHK_dominant_foot CHECK (dominant_foot IN ('R', 'L')),
    CONSTRAINT CHK_build CHECK (build IN ('lean', 'robust'))
);

CREATE TABLE Team (
    team_name varchar(50) PRIMARY KEY,
    league varchar(50) NOT NULL,
    country varchar(50)
);

CREATE TABLE Contract (
    team_name varchar(50),
    player_id integer,
    start_date date,
    end_date date NOT NULL,
    PRIMARY KEY (team_name, player_id, start_date),
    CONSTRAINT FK_Contract_Player FOREIGN KEY (player_id) REFERENCES Player(player_id),
    CONSTRAINT FK_Contract_Team FOREIGN KEY (team_name) REFERENCES Team(team_name),
    CONSTRAINT CHK_contract_dates CHECK (end_date >= start_date)
);

-- value_mln has two decimals: many young keepers are valued under 1 mln (0.60 = 600k)
CREATE TABLE FinancialValuation (
    valuation_id integer PRIMARY KEY AUTO_INCREMENT,
    valuation_date date NOT NULL,
    value_mln decimal(6,2) NOT NULL,
    player_id integer NOT NULL,
    CONSTRAINT FK_FinancialValuation_Player FOREIGN KEY (player_id) REFERENCES Player(player_id),
    CONSTRAINT UQ_player_valuation_date UNIQUE (player_id, valuation_date),
    CONSTRAINT CHK_value_mln CHECK (value_mln > 0)
);

-- league stays on Game and not only on Team because cup games (Coppa Italia, FA Cup...) are stored too
CREATE TABLE Game (
    home_team varchar(50),
    away_team varchar(50),
    game_date date,
    league varchar(50) NOT NULL,
    PRIMARY KEY (home_team, away_team, game_date),
    CONSTRAINT FK_Game_HomeTeam FOREIGN KEY (home_team) REFERENCES Team(team_name),
    CONSTRAINT FK_Game_AwayTeam FOREIGN KEY (away_team) REFERENCES Team(team_name),
    CONSTRAINT CHK_game_teams CHECK (home_team <> away_team)
);

-- goals_conceded does not count own goals: PSxG only covers shots, so own goals would distort PSxG - GA.
-- For the same reason every goal conceded is also a shot on target faced.
CREATE TABLE Performance (
    player_id integer,
    home_team varchar(50),
    away_team varchar(50),
    game_date date,
    psxg decimal(4,2),
    minutes_played integer NOT NULL,
    pass_completion_perc decimal(5,2),
    goals_conceded integer NOT NULL,
    high_claims integer,
    plays_at_home bool,
    shots_on_target_faced integer,
    crosses_faced integer,
    def_actions_outside_box integer,
    launch_perc decimal(5,2),
    PRIMARY KEY (player_id, home_team, away_team, game_date),
    CONSTRAINT FK_Performance_Goalkeeper FOREIGN KEY (player_id) REFERENCES Goalkeeper(player_id),
    CONSTRAINT FK_Performance_Game FOREIGN KEY (home_team, away_team, game_date) REFERENCES Game(home_team, away_team, game_date),
    CONSTRAINT CHK_minutes_played CHECK (minutes_played BETWEEN 0 AND 120),
    CONSTRAINT CHK_goals_conceded CHECK (goals_conceded >= 0),
    CONSTRAINT CHK_psxg CHECK (psxg >= 0),
    CONSTRAINT CHK_pass_completion_perc CHECK (pass_completion_perc BETWEEN 0 AND 100),
    CONSTRAINT CHK_high_claims CHECK (high_claims >= 0),
    CONSTRAINT CHK_shots_on_target_faced CHECK (shots_on_target_faced >= goals_conceded),
    CONSTRAINT CHK_crosses_faced CHECK (crosses_faced >= 0),
    CONSTRAINT CHK_def_actions_outside_box CHECK (def_actions_outside_box >= 0),
    CONSTRAINT CHK_launch_perc CHECK (launch_perc BETWEEN 0 AND 100)
);

CREATE TABLE Scout (
    badge_number varchar(12) PRIMARY KEY,
    first_name varchar(50),
    last_name varchar(50),
    assigned_country varchar(50)
);

CREATE TABLE Report (
    report_id integer PRIMARY KEY AUTO_INCREMENT,
    positioning_score integer,
    reflexes_score integer,
    leadership_score integer,
    distribution_score integer,
    player_id integer NOT NULL,
    badge_number varchar(12) NOT NULL,
    home_team varchar(50),
    away_team varchar(50),
    game_date date,
    CONSTRAINT FK_Report_Goalkeeper FOREIGN KEY (player_id) REFERENCES Goalkeeper(player_id),
    CONSTRAINT FK_Report_Game FOREIGN KEY (home_team, away_team, game_date) REFERENCES Game(home_team, away_team, game_date),
    CONSTRAINT FK_Report_Scout FOREIGN KEY (badge_number) REFERENCES Scout(badge_number),
    CONSTRAINT CHK_report_scores CHECK (
        distribution_score BETWEEN 1 AND 10 AND
        reflexes_score BETWEEN 1 AND 10 AND
        leadership_score BETWEEN 1 AND 10 AND
        positioning_score BETWEEN 1 AND 10
    )
);

-- Optimization Indexes
-- No index on Performance(player_id): it is already the first column of the primary key.
-- Goalkeeper (300 rows) and Team (100 rows) are too small for an index on height or league to be used.
CREATE INDEX IDX_birth_date ON Player(birth_date) USING BTREE;
CREATE INDEX IDX_Report_player_id ON Report(player_id) USING BTREE;
CREATE INDEX IDX_end_date ON Contract(end_date) USING BTREE;
CREATE INDEX IDX_Performance_game_date ON Performance(game_date) USING BTREE;
