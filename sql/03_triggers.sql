USE Goalkeepers_Statistics;

DROP TRIGGER IF EXISTS TRG_prevent_double_performance;
DROP TRIGGER IF EXISTS TRG_set_plays_at_home;

-- Prevent a goalkeeper from registering two performances on the exact same date
DELIMITER $$
CREATE TRIGGER TRG_prevent_double_performance
BEFORE INSERT ON Performance
FOR EACH ROW
BEGIN
   IF EXISTS(SELECT * FROM Performance WHERE player_id = NEW.player_id AND game_date = NEW.game_date)
    THEN SIGNAL sqlstate '45000' SET message_text = 'A player cannot play two games on the same day.';
    END IF;
END $$
DELIMITER ;

-- plays_at_home is the redundancy kept on purpose in docs/ARCHITECTURE.md (4.1). It is derived here from
-- Contract and Game instead of trusting the value in the INSERT, otherwise nothing keeps it correct.
DELIMITER $$
CREATE TRIGGER TRG_set_plays_at_home
BEFORE INSERT ON Performance
FOR EACH ROW
BEGIN
    IF EXISTS(SELECT * FROM Contract WHERE player_id = NEW.player_id AND team_name = NEW.home_team
              AND NEW.game_date BETWEEN start_date AND end_date)
    THEN SET NEW.plays_at_home = TRUE;
    ELSEIF EXISTS(SELECT * FROM Contract WHERE player_id = NEW.player_id AND team_name = NEW.away_team
                  AND NEW.game_date BETWEEN start_date AND end_date)
    THEN SET NEW.plays_at_home = FALSE;
    ELSE SIGNAL sqlstate '45000' SET message_text = 'The goalkeeper has no contract with either team on the game date.';
    END IF;
END $$
DELIMITER ;
