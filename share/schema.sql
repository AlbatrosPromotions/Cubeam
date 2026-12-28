-- Only sums. There is no row for a Mac, a person, a day or an address, so nothing here can lead back to one of them.
CREATE TABLE IF NOT EXISTS facts (
  month TEXT NOT NULL,
  kind TEXT NOT NULL,
  a TEXT NOT NULL,
  b TEXT NOT NULL,
  macs INTEGER NOT NULL,
  sum INTEGER NOT NULL,
  PRIMARY KEY (month, kind, a, b)
) WITHOUT ROWID;
-- Numbers made up for one packet, kept five weeks so that one that arrives twice counts once.
CREATE TABLE IF NOT EXISTS packets (id TEXT PRIMARY KEY, day TEXT NOT NULL, fresh INTEGER NOT NULL DEFAULT 1) WITHOUT ROWID;
-- Who may look at the results: a link that opens once, and the visits begun with one. Only prints of the keys, never the keys.
CREATE TABLE IF NOT EXISTS doors (print TEXT PRIMARY KEY, kind TEXT NOT NULL, until INTEGER NOT NULL) WITHOUT ROWID;
