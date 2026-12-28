-- Only sums. There is no row for a Mac, a person, a day or an address.
-- While only one or two Macs send, a sum is still one person's own, so the page names no app until there are three (`FEW` in page.js).
-- `terms`: which ones people had agreed to when they sent it. What was promised then holds for these rows for good.
CREATE TABLE IF NOT EXISTS facts (
  month TEXT NOT NULL,
  terms INTEGER NOT NULL,
  kind TEXT NOT NULL,
  a TEXT NOT NULL,
  b TEXT NOT NULL,
  macs INTEGER NOT NULL,
  sum INTEGER NOT NULL,
  PRIMARY KEY (month, terms, kind, a, b)
) WITHOUT ROWID;
-- Numbers made up for one packet, kept five weeks so that one that arrives twice counts once. `lines`: how many came with it, for the limit of a day.
CREATE TABLE IF NOT EXISTS packets (id TEXT PRIMARY KEY, day TEXT NOT NULL, fresh INTEGER NOT NULL DEFAULT 1, lines INTEGER NOT NULL DEFAULT 0) WITHOUT ROWID;
-- Who may look at the results: a link that opens once, and the visits begun with one. Only prints of the keys, never the keys.
CREATE TABLE IF NOT EXISTS doors (print TEXT PRIMARY KEY, kind TEXT NOT NULL, until INTEGER NOT NULL) WITHOUT ROWID;
