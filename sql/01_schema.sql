CREATE DATABASE IF NOT EXISTS Goalkeepers_Statistics;
USE Goalkeepers_Statistics;

CREATE TABLE Player (
    player_id integer PRIMARY KEY AUTO_INCREMENT,
    first_name varchar(50),
    last_name varchar(50),
    birth_date date,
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
    CONSTRAINT CHK_dominant_foot CHECK (dominant_foot IN ('R', 'L')),
    CONSTRAINT CHK_build CHECK (build IN ('lean', 'robust'))
);

CREATE TABLE Team (
    team_name varchar(50) PRIMARY KEY,
    league varchar(50),
    country varchar(50)
);

CREATE TABLE Contract (
    team_name varchar(50),
    player_id integer,
    start_date date,
    end_date date,
    PRIMARY KEY (team_name, player_id, start_date),
    CONSTRAINT FK_Contract_Player FOREIGN KEY (player_id) REFERENCES Player(player_id),
    CONSTRAINT FK_Contract_Team FOREIGN KEY (team_name) REFERENCES Team(team_name),
    CONSTRAINT CHK_contract_dates CHECK (end_date >= start_date)
);

CREATE TABLE FinancialValuation (
    valuation_id integer PRIMARY KEY AUTO_INCREMENT,
    valuation_date date,
    value_mln integer,
    player_id integer NOT NULL,
    CONSTRAINT FK_FinancialValuation_Player FOREIGN KEY (player_id) REFERENCES Player(player_id),
    CONSTRAINT CHK_value_mln CHECK (value_mln > 0)
);

CREATE TABLE Game (
    home_team varchar(50),
    away_team varchar(50),
    game_date date,
    league varchar(50),
    PRIMARY KEY (home_team, away_team, game_date)
);

CREATE TABLE Performance (
    player_id integer,
    home_team varchar(50),
    away_team varchar(50),
    game_date date,
    psxg float,
    minutes_played integer,
    pass_completion_perc float,
    goals_conceded integer NOT NULL,
    high_claims integer,
    plays_at_home bool,
    PRIMARY KEY (player_id, home_team, away_team, game_date),
    CONSTRAINT FK_Performance_Goalkeeper FOREIGN KEY (player_id) REFERENCES Goalkeeper(player_id),
    CONSTRAINT FK_Performance_Game FOREIGN KEY (home_team, away_team, game_date) REFERENCES Game(home_team, away_team, game_date),
    CONSTRAINT CHK_minutes_played CHECK (minutes_played BETWEEN 0 AND 100),
    CONSTRAINT CHK_goals_conceded CHECK (goals_conceded >= 0),
    CONSTRAINT CHK_pass_completion_perc CHECK (pass_completion_perc BETWEEN 0 AND 100)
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
CREATE INDEX IDX_birth_date ON Player(birth_date) USING BTREE;
CREATE INDEX IDX_height ON Goalkeeper(height) USING BTREE;
CREATE INDEX IDX_Report_player_id ON Report(player_id) USING BTREE;
CREATE INDEX IDX_Performance_player_id ON Performance(player_id) USING BTREE;
CREATE INDEX IDX_league ON Team(league) USING BTREE;