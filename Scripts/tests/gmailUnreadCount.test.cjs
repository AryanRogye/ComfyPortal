const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname, '../../Shared/Features/WebKit/Javascript/gmail_unread_count.js'), 'utf8');

function install(origin, pathname, framed = false, title = '') {
    const window = {};
    window.top = framed ? {} : window;
    const state = { requests: [], badges: [], document: { title, querySelector: () => ({}) } };
    const counts = ['4', '4', 'invalid', '0'];
    const context = vm.createContext({
        location: { origin, pathname }, window,
        document: state.document,
        MutationObserver: class {
            constructor(callback) { state.changed = callback; }
            observe() {}
        },
        navigator: { setAppBadge: count => state.badges.push(count) },
        fetch(url) {
            state.requests.push(url);
            return { ok: true, text: () => '<feed><fullcount>' + counts.shift() + '</fullcount></feed>' };
        },
        setTimeout(callback, delay) {
            assert.equal(delay, 30000);
            state.poll = callback;
        }
    });
    state.inject = () => vm.runInContext(source, context);
    state.inject();
    return state;
}

test('ignores other origins, non-mail paths and subframes', () => {
    for (const state of [
        install('https://example.org', '/mail/'),
        install('https://mail.google.com', '/chat/'),
        install('https://mail.google.com', '/mail/', true)
    ]) {
        assert.deepEqual(state.requests, []);
        assert.equal(state.poll, undefined);
    }
});

test('polls the selected account, skips duplicate and invalid counts, and sends zero', async () => {
    const state = install('https://mail.google.com', '/mail/u/1/');
    state.inject();
    await new Promise(resolve => setImmediate(resolve));
    assert.deepEqual(state.requests, ['https://mail.google.com/mail/u/1/feed/atom']);
    await state.poll();
    await state.poll();
    await state.poll();
    assert.deepEqual(state.badges, [4, 0]);
});

test('inbox title changes update the badge immediately without fetching', async () => {
    const state = install('https://mail.google.com', '/mail/u/0/', false, 'Inbox (1,234) - Gmail');
    const observer = state.changed;
    state.inject();
    assert.equal(state.changed, observer);
    await new Promise(resolve => setImmediate(resolve));
    state.document.title = 'Inbox - Gmail';
    state.changed();
    assert.deepEqual(state.badges, [1234, 0]);
    assert.deepEqual(state.requests, []);
});
