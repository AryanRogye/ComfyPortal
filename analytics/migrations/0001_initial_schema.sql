-- Migration number: 0001 	 2026-12-08T02:02:39.058Z
CREATE TABLE weekly_checkins (
    token TEXT NOT NULL,
    week TEXT NOT NULL,
    PRIMARY KEY (week, token)
);

CREATE TABLE weekly_rollups (
    week TEXT PRIMARY KEY NOT NULL,
    active_count INTEGER NOT NULL CHECK (active_count >= 0)
);
