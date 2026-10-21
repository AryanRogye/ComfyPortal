const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../../Shared/Features/WebKit/Javascript/pictureInPicture.js'), 'utf8');

function player(overrides = {}) {
    return Object.assign(new EventTarget(), {
        readyState: 4, videoWidth: 1920, paused: false, ended: false,
        webkitPresentationMode: 'inline'
    }, overrides);
}

function install(videos) {
    const document = { querySelectorAll: () => videos, pictureInPictureElement: null };
    const window = {};
    vm.runInNewContext(source, { document, window, setTimeout, clearTimeout });
    return { pip: window.__comfyPiP, document };
}

function webkitPlayer(overrides = {}) {
    return player({
        webkitSupportsPresentationMode: mode => mode === 'picture-in-picture',
        webkitSetPresentationMode(mode) {
            this.webkitPresentationMode = mode;
            this.dispatchEvent(new Event('webkitpresentationmodechanged'));
        },
        ...overrides
    });
}

test('WebKit-only video enters, reports active, and toggles back inline', async () => {
    const video = webkitPlayer();
    const { pip } = install([video]);
    const entered = await pip.toggle();
    assert.equal(entered.success, true);
    assert.equal(entered.api, 'webkit');
    assert.equal(pip.isActive(), true);
    assert.equal((await pip.toggle()).reason, 'exited');
    assert.equal(video.webkitPresentationMode, 'inline');
    assert.equal(pip.isActive(), false);
});

test('standard API promises are awaited for entry and exit', async () => {
    const video = player();
    const { pip, document } = install([video]);
    video.requestPictureInPicture = async () => {
        await Promise.resolve();
        document.pictureInPictureElement = video;
    };
    document.exitPictureInPicture = async () => { document.pictureInPictureElement = null; };
    assert.equal((await pip.enter()).success, true);
    assert.equal((await pip.exit()).success, true);
    assert.equal(pip.isActive(), false);
});

test('selects loaded playing video over unloaded and paused players', async () => {
    const unloaded = player({ readyState: 0, videoWidth: 0 });
    const paused = webkitPlayer({ paused: true });
    const playing = webkitPlayer();
    const { pip } = install([unloaded, paused, playing]);
    assert.equal((await pip.enter()).success, true);
    assert.equal(playing.webkitPresentationMode, 'picture-in-picture');
    assert.equal(paused.webkitPresentationMode, 'inline');
});

test('standard API is used when WebKit reports unsupported', async () => {
    const video = webkitPlayer({ webkitSupportsPresentationMode: () => false });
    const { pip, document } = install([video]);
    video.requestPictureInPicture = async () => { document.pictureInPictureElement = video; };
    assert.equal((await pip.enter()).api, 'standard');
});

test('entry and exit are idempotent', async () => {
    const { pip } = install([webkitPlayer()]);
    assert.equal((await pip.exit()).reason, 'already-inactive');
    await pip.enter();
    assert.equal((await pip.enter()).reason, 'already-active');
});

test('missing video and unsupported APIs return actionable reasons', async () => {
    assert.equal((await install([]).pip.enter()).reason, 'no-ready-video');
    assert.equal((await install([player()]).pip.enter()).reason, 'unsupported-api');
});

test('media rejection is returned to the caller', async () => {
    const video = player({ requestPictureInPicture: async () => {
        throw new DOMException('User activation required', 'NotAllowedError');
    } });
    const result = await install([video]).pip.enter();
    assert.equal(result.success, false);
    assert.match(result.reason, /NotAllowedError: User activation required/);
});

test('WebKit silent refusal times out instead of reporting success', async () => {
    const { pip } = install([webkitPlayer({ webkitSetPresentationMode() {} })]);
    const result = await pip.enter();
    assert.equal(result.success, false);
    assert.match(result.reason, /Presentation mode did not change/);
});
