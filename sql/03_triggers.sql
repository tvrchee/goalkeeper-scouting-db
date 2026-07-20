USE Goalkeepers_Statistics;

-- Prevent a goalkeeper from registering two performances on the exact same date
DELIMITER $$
CREATE TRIGGER TRG_prevent_double_performance
BEFORE INSERT ON Performance
FOR EACH ROW 
BEGIN
   IF EXISTS(SELECT * FROM Performance WHERE player_id = NEW.player_id AND game_date = NEW.game_date)
    THEN SIGNAL sqlstate '45000' SET message_text = "A player cannot play two games on the same day.";
    END IF;
END $$
DELIMITER ;