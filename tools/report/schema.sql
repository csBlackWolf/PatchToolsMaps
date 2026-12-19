CREATE TABLE IF NOT EXISTS reports(day INTEGER,client TEXT,version TEXT,build INTEGER,fault TEXT,hits INTEGER,PRIMARY KEY(day,client,version,build,fault));
CREATE VIEW IF NOT EXISTS meldungen AS SELECT date(day*86400,'unixepoch') AS datum, CASE client WHEN 'F' THEN 'Forever' ELSE 'Classic Era' END AS spiel,version,build,fault AS fehler,hits AS anzahl FROM reports WHERE build<>999999 ORDER BY day DESC,hits DESC;
CREATE TABLE IF NOT EXISTS diagnostics(id INTEGER PRIMARY KEY AUTOINCREMENT,day INTEGER NOT NULL,client TEXT,version TEXT,build INTEGER,fault TEXT,details TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS diagnostics_day ON diagnostics(day);
