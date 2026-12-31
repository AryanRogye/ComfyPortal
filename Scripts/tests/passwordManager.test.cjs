const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../../Shared/Features/WebKit/Javascript/passwordManager.js'), 'utf8');

class Element {
    constructor(props = {}) { this.dataset = {}; Object.assign(this, props); }
    getAttribute(name) { return this[name] ?? null; }
    getBoundingClientRect() { return { x: 0, y: 0, width: 100, height: 20 }; }
    closest(selector) { return selector.includes('button') && this.isButton ? this : null; }
}
class HTMLInputElement extends Element {}
class HTMLFormElement extends Element {
    querySelectorAll() { return this.inputs; }
}

/// Loads the script on a page with one form, and collects the messages it sends to the app.
function page(url, fields, formProps = {}) {
    const messages = [];
    const listeners = {};
    const form = new HTMLFormElement(formProps);
    form.inputs = fields.map(field => new HTMLInputElement({ value: '', autocomplete: '', form, ...field }));
    vm.runInNewContext(source, {
        window: {
            webkit: { messageHandlers: { comfyPasswordManager: { postMessage: message => messages.push(message) } } },
            addEventListener() {}
        },
        document: { addEventListener: (name, listener) => { listeners[name] = listener; }, querySelectorAll: () => form.inputs },
        location: new URL(url),
        getComputedStyle: () => ({ display: 'block', visibility: 'visible' }),
        crypto: { randomUUID: () => 'id' },
        Element, HTMLInputElement, HTMLFormElement, setTimeout, clearTimeout, console
    });
    return {
        messages,
        focus: () => listeners.focusin({ target: form.inputs[0] }),
        submit: () => listeners.submit({ target: form }),
        click: label => listeners.click({ target: new Element({ isButton: true, textContent: label, form }) })
    };
}

const hulu = 'https://auth.hulu.com/web/login/enter-email';

test('email-only login screen reports focus with no password fields', () => {
    const login = page(hulu, [{ type: 'email', name: 'email' }]);
    login.focus();
    assert.equal(login.messages[0].type, 'focus');
    assert.equal(login.messages[0].focus.action, 'login');
    assert.ok(login.messages[0].focus.usernameFieldID);
    assert.equal(login.messages[0].focus.passwordFieldIDs.length, 0);
});

test('username autocomplete counts as a login on any address', () => {
    const login = page('https://example.com/', [{ type: 'email', autocomplete: 'username webauthn' }]);
    login.focus();
    assert.equal(login.messages.length, 1);
});

test('newsletter boxes and ordinary email fields are ignored', () => {
    for (const other of [
        page('https://example.com/', [{ type: 'email', name: 'email', value: 'a@b.c' }]),
        page('https://example.com/authors', [{ type: 'email', name: 'email', value: 'a@b.c' }]),
        page(hulu, [{ type: 'email', name: 'email', value: 'a@b.c' }], { id: 'newsletter-form' })
    ]) {
        other.focus();
        other.click('Continue');
        assert.deepEqual(other.messages, []);
    }
});

test('continuing from the email screen sends only the email', () => {
    for (const label of ['Continue', 'Next']) {
        const login = page(hulu, [{ type: 'email', name: 'email', value: ' me@example.com ' }]);
        login.click(label);
        assert.equal(JSON.stringify(login.messages), JSON.stringify([{ type: 'username', username: 'me@example.com' }]));
    }
});

test('password screen still submits right after the email was sent', () => {
    const login = page('https://auth.hulu.com/web/login/enter-password', [{ type: 'password', name: 'password', value: 'secret' }]);
    login.focus();
    login.submit();
    assert.deepEqual(login.messages.map(message => message.type), ['focus', 'submit']);
    assert.equal(login.messages[1].submission.username, null);
    assert.equal(login.messages[1].submission.password, 'secret');
});
