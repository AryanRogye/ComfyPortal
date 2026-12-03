const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../../Shared/Features/WebKit/Javascript/setVisibilityState.js'), 'utf8');

test('Visibility stays native until overridden and can be restored', () => {
    let nativeState = 'hidden';
    class TestDocument extends EventTarget {
        get visibilityState() { return nativeState; }
        get hidden() { return nativeState === 'hidden'; }
    }

    const document = new TestDocument();
    const window = {};
    const changes = [];
    document.addEventListener('visibilitychange', () => changes.push(document.visibilityState));
    vm.runInNewContext(source, { document, window, Event });

    assert.equal(document.visibilityState, 'hidden');
    assert.equal(document.hidden, true);
    assert.equal(window.setVisibilityState('invalid'), false);
    assert.equal(Object.hasOwn(document, 'visibilityState'), false);

    assert.equal(window.setVisibilityState('visible'), true);
    assert.equal(document.visibilityState, 'visible');
    assert.equal(document.hidden, false);
    assert.equal(window.setVisibilityState('null'), false);
    assert.equal(document.visibilityState, 'visible');
    window.setVisibilityState('visible');
    window.setVisibilityState('hidden');
    assert.equal(document.hidden, true);

    nativeState = 'visible';
    assert.equal(document.visibilityState, 'hidden');
    assert.equal(window.setVisibilityState(null), true);
    assert.equal(document.visibilityState, 'visible');
    assert.equal(document.hidden, false);
    assert.equal(Object.hasOwn(document, 'visibilityState'), false);
    assert.deepEqual(changes, ['visible', 'hidden', 'visible']);
});
