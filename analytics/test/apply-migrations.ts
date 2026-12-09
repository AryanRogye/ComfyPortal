import { applyD1Migrations, env } from "cloudflare:test";

// Runs before each test file. Already-applied migrations are skipped,
// so this is safe to run more than once against the same database.
await applyD1Migrations(env.comfyportal_analytics, env.TEST_MIGRATIONS);
