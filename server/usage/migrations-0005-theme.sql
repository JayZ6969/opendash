-- The theme in use, by its id in the app's list, sent from OpenDash 0.4 on.
-- Run once on the live database, before deploying the Worker:
--   npx wrangler d1 execute opendash-usage --remote --file migrations-0005-theme.sql
ALTER TABLE pings ADD COLUMN theme TEXT NOT NULL DEFAULT '';
