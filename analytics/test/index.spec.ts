import { createExecutionContext, createScheduledController, env, waitOnExecutionContext } from 'cloudflare:test';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import worker from '../src/index';

const IncomingRequest = Request<unknown, IncomingRequestCfProperties>;

const BASE_URL = 'https://analytics.test';
const db = env.comfyportal_analytics;

// Fixed clock for most tests: Monday 2026-12-07 12:00 UTC is in ISO week 2026-W50.
const DEFAULT_NOW = '2026-12-07T12:00:00.000Z';
const CURRENT_WEEK = '2026-W50';

// Valid version 4 UUIDs used as client tokens.
const TOKEN_A = '3f2b8c1e-9d4a-4b6e-8f10-2a7c5d9e1b34';
const TOKEN_B = 'a1b2c3d4-e5f6-4a7b-9c8d-0e1f2a3b4c5d';
const TOKEN_C = '00000000-0000-4000-8000-000000000000';
const TOKEN_D = 'ffffffff-ffff-4fff-bfff-ffffffffffff';

// The local rate limiter keeps its counts for the whole run (and across watch-mode reruns),
// so every request gets its own client IP unless a test passes one on purpose.
const RUN_ID = crypto.randomUUID().slice(0, 4);
let nextClientNumber = 0;

/// Makes a client IP that no other request in this run uses, e.g. `fd00:1a2b::7`.
function uniqueClientIP(): string {
	nextClientNumber += 1;
	return `fd00:${RUN_ID}::${nextClientNumber.toString(16)}`;
}

/// Sends a request straight to the worker's fetch handler and waits for any background work.
async function send(options: { path?: string; method?: string; body?: BodyInit | null; ip?: string | null } = {}): Promise<Response> {
	const { path = '/check-in', method = 'POST', body = null, ip = uniqueClientIP() } = options;
	const headers = ip === null ? undefined : { 'CF-Connecting-IP': ip };
	const request = new IncomingRequest(BASE_URL + path, { method, body, headers });
	const ctx = createExecutionContext();
	const response = await worker.fetch(request, env, ctx);
	await waitOnExecutionContext(ctx);
	return response;
}

/// Sends a check-in with a JSON body, e.g. `checkIn(TOKEN_A, '2026-W50')`.
function checkIn(token: unknown, week: unknown, ip?: string): Promise<Response> {
	return send({ body: JSON.stringify({ token, week }), ip });
}

/// Runs the cron handler the same way Cloudflare would at the current (fake) time.
async function runRollup(): Promise<void> {
	const ctx = createExecutionContext();
	await worker.scheduled(createScheduledController({ scheduledTime: new Date(), cron: '0 3 * * *' }), env, ctx);
	await waitOnExecutionContext(ctx);
}

async function allCheckins(): Promise<{ token: string; week: string }[]> {
	const { results } = await db.prepare('SELECT token, week FROM weekly_checkins ORDER BY week, token').all<{ token: string; week: string }>();
	return results;
}

async function allRollups(): Promise<{ week: string; active_count: number }[]> {
	const { results } = await db
		.prepare('SELECT week, active_count FROM weekly_rollups ORDER BY week')
		.all<{ week: string; active_count: number }>();
	return results;
}

async function seedCheckins(rows: [token: string, week: string][]): Promise<void> {
	await db.batch(rows.map(([token, week]) => db.prepare('INSERT INTO weekly_checkins (token, week) VALUES (?, ?)').bind(token, week)));
}

/// Makes `n` distinct, valid, lowercase v4 UUIDs, e.g. `00000000-0000-4000-8000-000000000001`.
function makeTokens(n: number, prefix = '00000000'): string[] {
	return Array.from({ length: n }, (_, i) => `${prefix}-0000-4000-8000-${String(i + 1).padStart(12, '0')}`);
}

function setNow(iso: string): void {
	vi.setSystemTime(new Date(iso));
}

beforeEach(async () => {
	// Only Date is faked so D1 and other runtime timers behave normally.
	vi.useFakeTimers({ toFake: ['Date'] });
	setNow(DEFAULT_NOW);
	await db.batch([db.prepare('DELETE FROM weekly_checkins'), db.prepare('DELETE FROM weekly_rollups')]);
});

afterEach(() => {
	vi.useRealTimers();
});

describe('routing', () => {
	it.each(['/', '/check-in/', '/checkin', '/CHECK-IN', '/check-in/extra', '/api/check-in'])('returns 404 for path %s', async (path) => {
		const response = await send({ path, body: JSON.stringify({ token: TOKEN_A, week: CURRENT_WEEK }) });
		expect(response.status).toBe(404);
		expect(await response.text()).toBe('Not Found');
	});

	it('ignores the query string when matching the path', async () => {
		const response = await send({ path: '/check-in?source=test', body: JSON.stringify({ token: TOKEN_A, week: CURRENT_WEEK }) });
		expect(response.status).toBe(200);
	});

	it.each(['GET', 'HEAD', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'])('returns 405 for %s /check-in', async (method) => {
		const hasBody = method !== 'GET' && method !== 'HEAD';
		const response = await send({ method, body: hasBody ? JSON.stringify({ token: TOKEN_A, week: CURRENT_WEEK }) : null });
		expect(response.status).toBe(405);
		expect(await allCheckins()).toEqual([]);
	});

	it('checks the path before the method', async () => {
		const response = await send({ path: '/nope', method: 'GET' });
		expect(response.status).toBe(404);
	});
});

describe('JSON body validation', () => {
	it.each([
		['no body', null],
		['an empty string', ''],
		['whitespace only', '   \n\t'],
		['truncated JSON', '{"token":'],
		['single quoted keys', "{'token': 'x'}"],
		['trailing comma', `{"token":"${TOKEN_A}","week":"${CURRENT_WEEK}",}`],
		['plain text', 'hello'],
		['two JSON values', '{}{}'],
	])('returns 400 Invalid Json for %s', async (_label, body) => {
		const response = await send({ body });
		expect(response.status).toBe(400);
		expect(await response.text()).toBe('Invalid Json');
	});

	it.each([
		['null', 'null'],
		['an empty array', '[]'],
		['an array of objects', JSON.stringify([{ token: TOKEN_A, week: CURRENT_WEEK }])],
		['a string', JSON.stringify('hello')],
		['a number', '42'],
		['a boolean', 'true'],
	])('returns 400 Invalid Json when the body is %s', async (_label, body) => {
		const response = await send({ body });
		expect(response.status).toBe(400);
		expect(await response.text()).toBe('Invalid Json');
	});

	it.each([
		['an empty object', {}, 'Missing token'],
		['only a week', { week: CURRENT_WEEK }, 'Missing token'],
		['only a token', { token: TOKEN_A }, 'Missing week'],
		['misspelled keys', { Token: TOKEN_A, Week: CURRENT_WEEK }, 'Missing token'],
	])('rejects %s', async (_label, body, message) => {
		const response = await send({ body: JSON.stringify(body) });
		expect(response.status).toBe(400);
		expect(await response.text()).toBe(message);
	});

	it.each([
		['null', null],
		['a number', 123],
		['a boolean', true],
		['an array', [TOKEN_A]],
		['an object', { value: TOKEN_A }],
	])('returns 400 Invalid token when token is %s', async (_label, token) => {
		const response = await checkIn(token, CURRENT_WEEK);
		expect(response.status).toBe(400);
		expect(await response.text()).toBe('Invalid token');
	});

	it.each([
		['null', null],
		['a number', 50],
		['a boolean', false],
		['an array', [CURRENT_WEEK]],
		['an object', { week: CURRENT_WEEK }],
	])('returns 400 Invalid week when week is %s', async (_label, week) => {
		const response = await checkIn(TOKEN_A, week);
		expect(response.status).toBe(400);
		expect(await response.text()).toBe('Invalid week');
	});

	it('accepts and ignores extra properties', async () => {
		const response = await send({ body: JSON.stringify({ token: TOKEN_A, week: CURRENT_WEEK, extra: { nested: [1, 2, 3] } }) });
		expect(response.status).toBe(200);
		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: CURRENT_WEEK }]);
	});
});

describe('UUID validation', () => {
	it.each([
		['an empty string', ''],
		['random text', 'not-a-uuid'],
		['no hyphens', '3f2b8c1e9d4a4b6e8f102a7c5d9e1b34'],
		['braces', `{${TOKEN_A}}`],
		['leading whitespace', ` ${TOKEN_A}`],
		['trailing whitespace', `${TOKEN_A} `],
		['trailing newline', `${TOKEN_A}\n`],
		['a non-hex character', '3f2b8c1e-9d4a-4b6e-8f10-2a7c5d9e1b3g'],
		['one character too short', TOKEN_A.slice(0, -1)],
		['one character too long', `${TOKEN_A}0`],
		['version 1', '3f2b8c1e-9d4a-1b6e-8f10-2a7c5d9e1b34'],
		['version 7', '3f2b8c1e-9d4a-7b6e-8f10-2a7c5d9e1b34'],
		['the nil UUID', '00000000-0000-0000-0000-000000000000'],
		['an invalid variant', '3f2b8c1e-9d4a-4b6e-cf10-2a7c5d9e1b34'],
	])('returns 400 Invalid UUID for %s', async (_label, token) => {
		const response = await checkIn(token, CURRENT_WEEK);
		expect(response.status).toBe(400);
		expect(await response.text()).toBe('Invalid UUID');
		expect(await allCheckins()).toEqual([]);
	});

	it('validates the token before the week', async () => {
		const response = await checkIn('not-a-uuid', 'not-a-week');
		expect(await response.text()).toBe('Invalid UUID');
	});

	it('stores tokens in lowercase', async () => {
		const response = await checkIn(TOKEN_A.toUpperCase(), CURRENT_WEEK);
		expect(response.status).toBe(200);
		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: CURRENT_WEEK }]);
	});

	it('deduplicates tokens that differ only by case', async () => {
		const mixedCase = TOKEN_A.split('')
			.map((c, i) => (i % 2 === 0 ? c.toUpperCase() : c))
			.join('');

		for (const token of [TOKEN_A, TOKEN_A.toUpperCase(), mixedCase]) {
			const response = await checkIn(token, CURRENT_WEEK);
			expect(response.status).toBe(200);
		}

		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: CURRENT_WEEK }]);
	});
});

describe('ISO week validation', () => {
	it.each([
		['an empty string', ''],
		['a missing W', '2026-50'],
		['a lowercase w', '2026-w50'],
		['an unpadded week', '2026-W5'],
		['week zero', '2026-W00'],
		['week 54', '2026-W54'],
		['week 99', '2026-W99'],
		['a date', '2026-12-07'],
		['trailing whitespace', `${CURRENT_WEEK} `],
		['a weekday suffix', `${CURRENT_WEEK}-1`],
	])('rejects %s', async (_label, week) => {
		const response = await checkIn(TOKEN_A, week);
		expect(response.status).toBe(400);
		expect(await response.text()).toBe('Invalid week');
	});

	it.each([
		['the previous week', '2026-W49'],
		['the next week', '2026-W51'],
		['the same week last year', '2025-W50'],
		['the same week next year', '2027-W50'],
	])('rejects %s', async (_label, week) => {
		const response = await checkIn(TOKEN_A, week);
		expect(response.status).toBe(400);
		expect(await response.text()).toBe('Invalid week');
		expect(await allCheckins()).toEqual([]);
	});

	// Expected weeks were checked against Python's date.isocalendar().
	it.each([
		['Monday start of week', '2026-12-07T00:00:00.000Z', '2026-W50'],
		['Sunday end of week', '2026-12-13T23:59:59.999Z', '2026-W50'],
		['Monday rollover', '2026-12-14T00:00:00.000Z', '2026-W51'],
		['Sunday before the rollover', '2026-12-06T23:59:59.999Z', '2026-W49'],
		['Dec 31 in a 53-week year', '2026-12-31T12:00:00.000Z', '2026-W53'],
		['Jan 1 belonging to the previous ISO year', '2027-01-01T12:00:00.000Z', '2026-W53'],
		['last moment of 2026-W53', '2027-01-03T23:59:59.999Z', '2026-W53'],
		['first moment of 2027-W01', '2027-01-04T00:00:00.000Z', '2027-W01'],
		['Dec 29 still in 2024-W52', '2024-12-29T23:59:59.999Z', '2024-W52'],
		['Dec 30 belonging to the next ISO year', '2024-12-30T00:00:00.000Z', '2025-W01'],
		['Jan 3 belonging to 2020-W53', '2021-01-03T12:00:00.000Z', '2020-W53'],
		['Jan 4 starting 2021-W01', '2021-01-04T00:00:00.000Z', '2021-W01'],
	])('at %s (%s) accepts only %s', async (_label, now, expectedWeek) => {
		setNow(now);

		const [year, week] = expectedWeek.split('-W').map(Number);
		const neighbours = [
			`${year}-W${String(week - 1).padStart(2, '0')}`,
			`${year}-W${String(week + 1).padStart(2, '0')}`,
			`${year - 1}-W${String(week).padStart(2, '0')}`,
			`${year + 1}-W${String(week).padStart(2, '0')}`,
		];
		for (const wrongWeek of neighbours) {
			expect((await checkIn(TOKEN_A, wrongWeek)).status, wrongWeek).toBe(400);
		}

		expect((await checkIn(TOKEN_A, expectedWeek)).status).toBe(200);
		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: expectedWeek }]);
	});

	it('uses UTC, not a local timezone, to decide the week', async () => {
		// 2026-12-13T23:30 in UTC-5 is already Monday 2026-12-14 in UTC.
		setNow('2026-12-13T23:30:00.000-05:00');
		expect((await checkIn(TOKEN_A, '2026-W50')).status).toBe(400);
		expect((await checkIn(TOKEN_A, '2026-W51')).status).toBe(200);
	});
});

describe('body size limit', () => {
	/// Builds a valid check-in JSON body padded to exactly `size` bytes.
	function paddedBody(size: number, padChar = 'x'): string {
		const base = JSON.stringify({ token: TOKEN_A, week: CURRENT_WEEK, pad: '' });
		const padBytes = new TextEncoder().encode(padChar).byteLength;
		const remaining = size - new TextEncoder().encode(base).byteLength;
		expect(remaining % padBytes).toBe(0);
		const body = JSON.stringify({ token: TOKEN_A, week: CURRENT_WEEK, pad: padChar.repeat(remaining / padBytes) });
		expect(new TextEncoder().encode(body).byteLength).toBe(size);
		return body;
	}

	it('accepts a body of exactly 512 bytes', async () => {
		const response = await send({ body: paddedBody(512) });
		expect(response.status).toBe(200);
	});

	it('rejects a body of 513 bytes with 413', async () => {
		const response = await send({ body: paddedBody(513) });
		expect(response.status).toBe(413);
		expect(await response.text()).toBe('Payload Too Large');
		expect(await allCheckins()).toEqual([]);
	});

	it('counts bytes rather than characters', async () => {
		// "é" is 2 bytes in UTF-8, so this body is 513 bytes but fewer characters.
		const body = paddedBody(513, 'é');
		expect(body.length).toBeLessThan(512);
		const response = await send({ body });
		expect(response.status).toBe(413);
	});

	it('rejects a large body even when the JSON is invalid', async () => {
		const response = await send({ body: 'x'.repeat(10_000) });
		expect(response.status).toBe(413);
	});

	it('rejects an oversized body that arrives in several chunks', async () => {
		const encoder = new TextEncoder();
		const chunks = [encoder.encode(paddedBody(512).slice(0, 300)), encoder.encode('y'.repeat(300))];
		const stream = new ReadableStream<Uint8Array>({
			start(controller) {
				for (const chunk of chunks) controller.enqueue(chunk);
				controller.close();
			},
		});
		const response = await send({ body: stream });
		expect(response.status).toBe(413);
	});

	it('accepts a valid body that arrives in several chunks', async () => {
		const encoder = new TextEncoder();
		const body = JSON.stringify({ token: TOKEN_A, week: CURRENT_WEEK });
		const stream = new ReadableStream<Uint8Array>({
			start(controller) {
				controller.enqueue(encoder.encode(body.slice(0, 10)));
				controller.enqueue(encoder.encode(body.slice(10)));
				controller.close();
			},
		});
		const response = await send({ body: stream });
		expect(response.status).toBe(200);
	});
});

describe('successful check-ins', () => {
	it('stores a check-in and returns 200 OK', async () => {
		const response = await checkIn(TOKEN_A, CURRENT_WEEK);
		expect(response.status).toBe(200);
		expect(await response.text()).toBe('OK');
		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: CURRENT_WEEK }]);
	});

	it('returns 200 for duplicate check-ins and stores one row', async () => {
		for (let i = 0; i < 3; i++) {
			const response = await checkIn(TOKEN_A, CURRENT_WEEK);
			expect(response.status).toBe(200);
		}
		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: CURRENT_WEEK }]);
	});

	it('stores one row per distinct token', async () => {
		for (const token of [TOKEN_A, TOKEN_B, TOKEN_C]) {
			expect((await checkIn(token, CURRENT_WEEK)).status).toBe(200);
		}
		expect(await allCheckins()).toHaveLength(3);
	});

	it('handles many concurrent duplicate check-ins', async () => {
		const responses = await Promise.all(Array.from({ length: 25 }, (_, i) => checkIn(i % 2 ? TOKEN_A : TOKEN_A.toUpperCase(), CURRENT_WEEK)));
		expect(responses.map((r) => r.status)).toEqual(Array(25).fill(200));
		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: CURRENT_WEEK }]);
	});

	it('ignores a check-in for a week that has already been rolled up', async () => {
		await db.prepare('INSERT INTO weekly_rollups (week, active_count) VALUES (?, ?)').bind(CURRENT_WEEK, 5).run();

		const response = await checkIn(TOKEN_A, CURRENT_WEEK);

		expect(response.status).toBe(200);
		expect(await allCheckins()).toEqual([]);
		expect(await allRollups()).toEqual([{ week: CURRENT_WEEK, active_count: 5 }]);
	});

	it('stores the same token again in a new week', async () => {
		expect((await checkIn(TOKEN_A, CURRENT_WEEK)).status).toBe(200);
		setNow('2026-12-14T00:00:00.000Z');
		expect((await checkIn(TOKEN_A, '2026-W51')).status).toBe(200);
		expect(await allCheckins()).toEqual([
			{ token: TOKEN_A, week: '2026-W50' },
			{ token: TOKEN_A, week: '2026-W51' },
		]);
	});
});

describe('weekly rollup', () => {
	it('does nothing when there are no check-ins', async () => {
		await runRollup();
		expect(await allRollups()).toEqual([]);
		expect(await allCheckins()).toEqual([]);
	});

	it('aggregates completed weeks, preserves the current week, and deletes rolled-up rows', async () => {
		await seedCheckins([
			[TOKEN_A, '2026-W48'],
			[TOKEN_A, '2026-W49'],
			[TOKEN_B, '2026-W49'],
			[TOKEN_C, '2026-W49'],
			[TOKEN_A, CURRENT_WEEK],
			[TOKEN_D, CURRENT_WEEK],
		]);

		await runRollup();

		expect(await allRollups()).toEqual([
			{ week: '2026-W48', active_count: 1 },
			{ week: '2026-W49', active_count: 3 },
		]);
		expect(await allCheckins()).toEqual([
			{ token: TOKEN_A, week: CURRENT_WEEK },
			{ token: TOKEN_D, week: CURRENT_WEEK },
		]);
	});

	it('only rolls up the current week once it has ended', async () => {
		await checkIn(TOKEN_A, CURRENT_WEEK);
		await checkIn(TOKEN_B, CURRENT_WEEK);

		setNow('2026-12-13T23:59:59.999Z');
		await runRollup();
		expect(await allRollups()).toEqual([]);
		expect(await allCheckins()).toHaveLength(2);

		setNow('2026-12-14T03:00:00.000Z');
		await runRollup();
		expect(await allRollups()).toEqual([{ week: CURRENT_WEEK, active_count: 2 }]);
		expect(await allCheckins()).toEqual([]);
	});

	it('orders weeks correctly across a calendar year boundary', async () => {
		setNow('2027-01-04T03:00:00.000Z');
		await seedCheckins([
			[TOKEN_A, '2026-W52'],
			[TOKEN_A, '2026-W53'],
			[TOKEN_B, '2026-W53'],
			[TOKEN_A, '2027-W01'],
		]);

		await runRollup();

		expect(await allRollups()).toEqual([
			{ week: '2026-W52', active_count: 1 },
			{ week: '2026-W53', active_count: 2 },
		]);
		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: '2027-W01' }]);
	});

	it('is idempotent when run again', async () => {
		await seedCheckins([
			[TOKEN_A, '2026-W49'],
			[TOKEN_B, '2026-W49'],
			[TOKEN_C, CURRENT_WEEK],
		]);

		await runRollup();
		const rollupsAfterFirstRun = await allRollups();
		const checkinsAfterFirstRun = await allCheckins();

		await runRollup();
		await runRollup();

		expect(await allRollups()).toEqual(rollupsAfterFirstRun);
		expect(await allCheckins()).toEqual(checkinsAfterFirstRun);
		expect(rollupsAfterFirstRun).toEqual([{ week: '2026-W49', active_count: 2 }]);
	});

	it('is idempotent across the daily cron runs of a week', async () => {
		await seedCheckins([[TOKEN_A, '2026-W49']]);
		for (const day of ['07', '08', '09', '10', '11', '12', '13']) {
			setNow(`2026-12-${day}T03:00:00.000Z`);
			await runRollup();
		}
		expect(await allRollups()).toEqual([{ week: '2026-W49', active_count: 1 }]);
	});

	it('rolls back the whole batch when the rollup insert fails', async () => {
		// An existing rollup row for 2026-W49 makes the INSERT hit the primary key constraint.
		await db.prepare('INSERT INTO weekly_rollups (week, active_count) VALUES (?, ?)').bind('2026-W49', 7).run();
		await seedCheckins([
			[TOKEN_A, '2026-W48'],
			[TOKEN_A, '2026-W49'],
			[TOKEN_B, '2026-W49'],
			[TOKEN_C, CURRENT_WEEK],
		]);
		const checkinsBefore = await allCheckins();

		await expect(runRollup()).rejects.toThrow(/UNIQUE constraint failed/);

		// Nothing was inserted (not even the unrelated 2026-W48) and nothing was deleted.
		expect(await allRollups()).toEqual([{ week: '2026-W49', active_count: 7 }]);
		expect(await allCheckins()).toEqual(checkinsBefore);
	});
});

describe('concurrency around the week rollover', () => {
	it('handles concurrent check-ins on both sides of the rollover', async () => {
		const lastWeekTokens = makeTokens(10, '11111111');
		const newWeekTokens = makeTokens(10, '22222222');

		// Last millisecond of 2026-W53: concurrent check-ins, half of them in uppercase.
		setNow('2027-01-03T23:59:59.999Z');
		const lateResponses = await Promise.all(
			lastWeekTokens.map((token, i) => checkIn(i % 2 ? token.toUpperCase() : token, '2026-W53')),
		);
		expect(lateResponses.map((r) => r.status)).toEqual(Array(10).fill(200));

		// First millisecond of 2027-W01: returning tokens, new tokens, and stale clients still sending 2026-W53.
		setNow('2027-01-04T00:00:00.000Z');
		const earlyResponses = await Promise.all([
			...lastWeekTokens.slice(0, 5).map((token) => checkIn(token, '2027-W01')),
			...newWeekTokens.map((token) => checkIn(token, '2027-W01')),
			...lastWeekTokens.slice(5).map((token) => checkIn(token, '2026-W53')),
		]);
		expect(earlyResponses.slice(0, 15).map((r) => r.status)).toEqual(Array(15).fill(200));
		expect(earlyResponses.slice(15).map((r) => r.status)).toEqual(Array(5).fill(400));

		setNow('2027-01-04T03:00:00.000Z');
		await runRollup();

		expect(await allRollups()).toEqual([{ week: '2026-W53', active_count: 10 }]);
		const remaining = await allCheckins();
		expect(remaining).toHaveLength(15);
		expect(remaining.every((row) => row.week === '2027-W01')).toBe(true);
	});

	it('keeps current-week check-ins that run concurrently with the rollup', async () => {
		const lastWeekTokens = makeTokens(20, '33333333');
		const thisWeekTokens = makeTokens(20, '44444444');
		await seedCheckins(lastWeekTokens.map((token) => [token, '2026-W53']));

		setNow('2027-01-04T03:00:00.000Z');
		const [, ...responses] = await Promise.all([runRollup(), ...thisWeekTokens.map((token) => checkIn(token, '2027-W01'))]);

		expect(responses.map((r) => r.status)).toEqual(Array(20).fill(200));
		expect(await allRollups()).toEqual([{ week: '2026-W53', active_count: 20 }]);
		const remaining = await allCheckins();
		expect(remaining).toHaveLength(20);
		expect(remaining.every((row) => row.week === '2027-W01')).toBe(true);
	});

	it('produces one rollup when two rollups run concurrently', async () => {
		await seedCheckins([
			[TOKEN_A, '2026-W49'],
			[TOKEN_B, '2026-W49'],
		]);

		const results = await Promise.allSettled([runRollup(), runRollup()]);

		// D1 runs each batch as a transaction, so the second sees the first's result.
		expect(results.map((r) => r.status)).toEqual(['fulfilled', 'fulfilled']);
		expect(await allRollups()).toEqual([{ week: '2026-W49', active_count: 2 }]);
		expect(await allCheckins()).toEqual([]);
	});
});

describe('database errors', () => {
	it('returns 503 when the check-in write fails', async () => {
		const failingEnv = {
			...env,
			comfyportal_analytics: {
				prepare: () => {
					throw new Error('simulated D1 outage');
				},
			} as unknown as D1Database,
		};
		const errorSpy = vi.spyOn(console, 'error').mockImplementation(() => {});

		const ctx = createExecutionContext();
		const response = await worker.fetch(
			new IncomingRequest(`${BASE_URL}/check-in`, {
				method: 'POST',
				body: JSON.stringify({ token: TOKEN_A, week: CURRENT_WEEK }),
				headers: { 'CF-Connecting-IP': uniqueClientIP() },
			}),
			failingEnv,
			ctx,
		);
		await waitOnExecutionContext(ctx);

		expect(response.status).toBe(503);
		expect(await response.text()).toBe('Service Unavailable');
		expect(errorSpy).toHaveBeenCalledWith('Check-in database write failed', expect.any(Error));
		errorSpy.mockRestore();
	});
});

describe('rate limiting', () => {
	// wrangler.jsonc: CHECK_IN_RATE_LIMITER allows 10 requests per 60 seconds per key.
	const LIMIT = 10;

	it('allows the limit and returns 429 with Retry-After after that', async () => {
		const ip = uniqueClientIP();
		for (let i = 0; i < LIMIT; i++) {
			expect((await checkIn(TOKEN_A, CURRENT_WEEK, ip)).status, `request ${i + 1}`).toBe(200);
		}

		const response = await checkIn(TOKEN_B, CURRENT_WEEK, ip);
		expect(response.status).toBe(429);
		expect(await response.text()).toBe('Too Many Requests');
		expect(response.headers.get('Retry-After')).toBe('60');
		expect(await allCheckins()).toEqual([{ token: TOKEN_A, week: CURRENT_WEEK }]);
	});

	it('limits each client IP separately', async () => {
		const busyIP = uniqueClientIP();
		for (let i = 0; i < LIMIT + 1; i++) await checkIn(TOKEN_A, CURRENT_WEEK, busyIP);
		expect((await checkIn(TOKEN_A, CURRENT_WEEK, busyIP)).status).toBe(429);

		expect((await checkIn(TOKEN_B, CURRENT_WEEK, uniqueClientIP())).status).toBe(200);
	});

	it('counts rejected requests, including wrong paths, toward the limit', async () => {
		const ip = uniqueClientIP();
		for (let i = 0; i < LIMIT; i++) {
			expect((await send({ path: '/nope', ip })).status).toBe(404);
		}
		expect((await checkIn(TOKEN_A, CURRENT_WEEK, ip)).status).toBe(429);
	});

	it('enforces the limit under concurrent requests', async () => {
		const ip = uniqueClientIP();
		const responses = await Promise.all(Array.from({ length: LIMIT + 5 }, () => checkIn(TOKEN_A, CURRENT_WEEK, ip)));
		const statuses = responses.map((r) => r.status).sort();
		expect(statuses.filter((s) => s === 200)).toHaveLength(LIMIT);
		expect(statuses.filter((s) => s === 429)).toHaveLength(5);
	});

	it('puts requests without CF-Connecting-IP in one shared "unknown" bucket', async () => {
		// Cloudflare always sets this header in production, so this only documents the fallback.
		// Other runs may already have used the bucket, so only check that it eventually fills.
		const statuses: number[] = [];
		for (let i = 0; i < LIMIT + 1; i++) statuses.push((await send({ path: '/nope', ip: null })).status);
		expect(statuses).toContain(429);
	});
});
