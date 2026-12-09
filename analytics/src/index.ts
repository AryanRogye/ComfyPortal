/**
 * Welcome to Cloudflare Workers! This is your first worker.
 *
 * - Run `npm run dev` in your terminal to start a development server
 * - Open a browser tab at http://localhost:8787/ to see your worker in action
 * - Run `npm run deploy` to publish your worker
 *
 * Bind resources to your worker in `wrangler.jsonc`. After adding bindings, a type definition for the
 * `Env` object can be regenerated with `npm run cf-typegen`.
 *
 * Learn more at https://developers.cloudflare.com/workers/
 */

export default {
  async fetch(
    request: Request,
    env: Env,
    ctx: ExecutionContext
  ): Promise<Response> {

    const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";

    const { success } = await env.CHECK_IN_RATE_LIMITER.limit({
      key: ip
    });

    if (!success) {
      return new Response("Too Many Requests", {
        status: 429,
        headers: {
          "Retry-After": "60"
        }
      })
    }

    const pathname = new URL(request.url).pathname;

    /// Make sure that pathname has /check-in
    if (pathname !== "/check-in") {
      return new Response("Not Found", { status: 404 });
    }
    /// Make sure that the method is POST
    if (request.method !== "POST") {
      return new Response("Method Not Allowed", { status: 405 });
    }

    /// Read the body, max is 512 bytes
    let body: unknown;
    try {
      const text = await readBodyLimited(request, 512);
      if (text === null) {
        return new Response("Payload Too Large", { status: 413 });
      }
      body = JSON.parse(text);
    } catch {
      return new Response("Invalid Json", { status: 400 })
    }
    /// Make sure body isnt null
    if (body === null) {
      return new Response("Invalid Json", { status: 400 })
    }
    /// If body is an array return invalid json
    if (Array.isArray(body)) {
      return new Response("Invalid Json", { status: 400 })
    }
    /// If body is not an object return invalid json
    if (typeof body !== "object") {
      return new Response("Invalid Json", { status: 400 })
    }
    /// Make sure the body has a token
    if (!("token" in body)) {
      return new Response("Missing token", { status: 400 })
    }
    /// Make sure the body has a week
    if (!("week" in body)) {
      return new Response("Missing week", { status: 400 })
    }
    /// Make sure that the token is a valid string
    if (typeof body.token !== "string") {
      return new Response("Invalid token", { status: 400 })
    }
    /// Make sure that the token is a valid uuid
    if (!isValidUUID(body.token)) {
      return new Response("Invalid UUID", { status: 400 })
    }
    /// Make sure that the week is a valid string
    if (typeof body.week !== "string") {
      return new Response("Invalid week", { status: 400 })
    }
    /// Make sure that the week is a valid for the week we're sending in
    if (body.week !== getCurrentISOWeek()) {
      return new Response("Invalid week", { status: 400 });
    }

    try {
    await env.comfyportal_analytics
      .prepare(`
        INSERT OR IGNORE INTO weekly_checkins (token, week)
        SELECT ?, ?
        WHERE NOT EXISTS (
            SELECT 1
            FROM weekly_rollups
            WHERE week = ?
        )
      `)
      .bind(body.token.toLowerCase(), body.week, body.week)
      .run()
    } catch (error) {
      console.error("Check-in database write failed", error);
      return new Response("Service Unavailable", { status: 503 });
    }

    return new Response("OK", { status: 200 });
  },

  async scheduled(
    controller: ScheduledController,
    env: Env,
    ctx: ExecutionContext
  ): Promise<void> {
    await rollupWeeklyCheckins(env)
  }
} satisfies ExportedHandler<Env>;

async function rollupWeeklyCheckins(env: Env): Promise<void> {
  const currentWeek = getCurrentISOWeek();

  const insertStatement: D1PreparedStatement = env.comfyportal_analytics
    .prepare(`
      INSERT INTO weekly_rollups (week, active_count)
      SELECT week, COUNT(*)
      FROM weekly_checkins
      WHERE week < ?
      GROUP BY week;
    `)
    .bind(currentWeek);

  const deleteStatement: D1PreparedStatement = env.comfyportal_analytics
    .prepare(`
      DELETE FROM weekly_checkins
      WHERE week < ?;
    `)
    .bind(currentWeek);

  await env.comfyportal_analytics.batch([
    insertStatement,
    deleteStatement
  ])
}

// MARK: - Helpers

function isValidUUID(token: string): boolean {
    const pattern = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
    return token.length === 36 && pattern.test(token);
}

function getCurrentISOWeek(now: Date = new Date()): string {
    const date = new Date(Date.UTC(
        now.getUTCFullYear(),
        now.getUTCMonth(),
        now.getUTCDate()
    ));

    /// Move to Thursday of the current ISO week
    const day = date.getUTCDay() || 7;
    date.setUTCDate(date.getUTCDate() + 4 - day);

    /// Get the ISO week year
    const year = date.getUTCFullYear();

    /// Calculate the week number
    const yearStart = new Date(Date.UTC(year, 0, 1));
    const days = (date.getTime() - yearStart.getTime()) / 86400000;
    const week = Math.ceil((days + 1) / 7);

    return `${year}-W${String(week).padStart(2, "0")}`;
}

async function readBodyLimited(request: Request, maxBytes: number): Promise<string | null> {
  if (!request.body) return "";

  const reader = request.body.getReader();
  const decoder = new TextDecoder();
  let size = 0;
  let text = "";

  while (true) {
    const { done, value } = await reader.read();
    if (done) break;

    size += value.byteLength;
    if (size > maxBytes) {
      await reader.cancel();
      return null; // too big
    }
    text += decoder.decode(value, { stream: true });
  }

  return text + decoder.decode();
}
