const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const source = fs.readFileSync(
    path.join(__dirname, '../../Shared/Features/WebKit/Javascript/passkeyRequestGuard.js'),
    'utf8'
);
const passkey = { publicKey: {} };

/// Loads the guard over fake credential functions that record what reaches macOS.
function loadGuard() {
    const native = [];
    const events = [];
    const listeners = {};

    function request(options) {
        return new Promise((resolve, reject) => {
            native.push({ options, resolve });
            const signal = options?.signal;
            if (signal?.aborted) return reject(signal.reason);
            signal?.addEventListener('abort', () => reject(signal.reason));
        });
    }
    class CredentialsContainer {
        get(options) { return request(options); }
        create(options) { return request(options); }
    }
    const window = {
        CredentialsContainer,
        PublicKeyCredential: {
            isConditionalMediationAvailable: async () => true,
            getClientCapabilities: async () => ({ conditionalGet: true, hybridTransport: true })
        },
        addEventListener: (name, listener) => { listeners[name] = listener; },
        webkit: { messageHandlers: { passkeyRequestGuard: { postMessage: message => events.push(message.event) } } }
    };
    vm.runInNewContext(source, { window, AbortController, DOMException });
    return { credentials: new CredentialsContainer(), window, native, events, listeners };
}

test('tells sites that passkey autofill is unavailable', async () => {
    const { window } = loadGuard();
    assert.equal(await window.PublicKeyCredential.isConditionalMediationAvailable(), false);
    const capabilities = await window.PublicKeyCredential.getClientCapabilities();
    assert.equal(capabilities.conditionalGet, false);
    assert.equal(capabilities.hybridTransport, true);
});

test('autofill never reaches macOS and does not block a real request', async () => {
    const { credentials, native, events } = loadGuard();
    const site = new AbortController();
    const autofill = credentials.get({ ...passkey, mediation: 'conditional', signal: site.signal });
    assert.equal(native.length, 0);

    const signIn = credentials.get(passkey);
    assert.equal(native.length, 1);
    native[0].resolve('credential');
    assert.equal(await signIn, 'credential');

    site.abort(new Error('site cancelled'));
    await assert.rejects(autofill, /site cancelled/);
    assert.deepEqual(events, ['installed', 'heldAutofill', 'started', 'succeeded']);
});

test('blocks an overlapping request, then allows the next one', async () => {
    const { credentials, native, events } = loadGuard();
    const first = credentials.get(passkey);
    await assert.rejects(credentials.get(passkey), { name: 'NotAllowedError' });
    await assert.rejects(credentials.create(passkey), { name: 'NotAllowedError' });
    assert.equal(native.length, 1);
    assert.equal(events.filter(event => event === 'blocked').length, 2);

    native[0].resolve('first');
    assert.equal(await first, 'first');
    const next = credentials.create(passkey);
    native[1].resolve('next');
    assert.equal(await next, 'next');
});

test('cancels when the site aborts or the page goes away', async () => {
    const { credentials, listeners } = loadGuard();
    const site = new AbortController();
    const aborted = credentials.get({ ...passkey, signal: site.signal });
    site.abort(new Error('site cancelled'));
    await assert.rejects(aborted, /site cancelled/);

    const leaving = credentials.get(passkey);
    listeners.pagehide();
    await assert.rejects(leaving, { name: 'AbortError' });
});

test('leaves other credential requests alone', () => {
    const { credentials, native } = loadGuard();
    const options = { password: true };
    credentials.get(options);
    credentials.get(options);
    assert.equal(native.length, 2);
    assert.equal(native[0].options, options);
});
