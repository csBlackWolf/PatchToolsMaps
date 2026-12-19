CREATE TABLE IF NOT EXISTS reports (
  day INTEGER NOT NULL,
  signature TEXT NOT NULL,
  PRIMARY KEY(day, signature)
);
CREATE TRIGGER IF NOT EXISTS purge_old AFTER INSERT ON reports BEGIN
  DELETE FROM reports WHERE day < NEW.day - 1;
END;
