-- The head unit's eMMC, sent from OpenDash 0.5 on.
-- Run once on the live database, before deploying the Worker:
--   npx wrangler d1 execute opendash-usage --remote --file migrations-0006-storage.sql
ALTER TABLE pings ADD COLUMN emmc_chip TEXT NOT NULL DEFAULT '';
ALTER TABLE pings ADD COLUMN emmc_year TEXT NOT NULL DEFAULT '';
ALTER TABLE pings ADD COLUMN emmc_life TEXT NOT NULL DEFAULT '';
ALTER TABLE pings ADD COLUMN emmc_eol TEXT NOT NULL DEFAULT '';
