const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../../Shared/Features/WebKit/Javascript/pictureInPicture.js'), 'utf8');

function player(overrides = {}) {
    return Object.assign(new EventTarget(), {
        readyState: 4, videoWidth: 1920, paused: false, ended: false,
        checkVisibility: () => true,
        getBoundingClientRect: () => ({ left: 0, top: 0, right: 800, bottom: 450 }),
        webkitPresentationMode: 'inline'
    }, overrides);
}

function install(videos) {
    const document = { querySelectorAll: () => videos, pictureInPictureElement: null };
    document.addEventListener = (name, listener) => { document[name] = listener; };
    const window = { innerWidth: 1280, innerHeight: 720 };
    vm.runInNewContext(source, { document, window, HTMLVideoElement: EventTarget, setTimeout, clearTimeout });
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

test('automatic PiP ignores previews even when they are the only players', async () => {
    const previews = [
        { muted: true }, { volume: 0 }, { audioTracks: [] }, { disablePictureInPicture: true },
        { checkVisibility: () => false },
        { getBoundingClientRect: () => ({ left: 0, top: 730, right: 800, bottom: 1100 }) },
        { getBoundingClientRect: () => ({ left: 0, top: 0, right: 120, bottom: 70 }) }
    ].map(webkitPlayer);
    assert.equal((await install(previews).pip.enter()).reason, 'no-ready-video');
});

test('ranks by visible area instead of page order or full player size', async () => {
    const clipped = webkitPlayer({
        getBoundingClientRect: () => ({ left: 0, top: 600, right: 1200, bottom: 1300 })
    });
    const main = webkitPlayer();
    await install([clipped, main]).pip.enter();
    assert.equal(main.webkitPresentationMode, 'picture-in-picture');
});

test('manual toggle allows muted playback', async () => {
    assert.equal((await install([webkitPlayer({ muted: true })]).pip.toggle()).success, true);
});

test('direct interaction takes priority until the player changes source', async () => {
    const main = webkitPlayer();
    const selected = webkitPlayer({ muted: true, currentSrc: 'first.mp4' });
    const { pip, document } = install([main, selected]);
    document.pointerdown({ target: selected, isTrusted: true });
    await pip.enter();
    assert.equal(selected.webkitPresentationMode, 'picture-in-picture');
    await pip.exit();
    selected.currentSrc = 'next.mp4';
    await pip.enter();
    assert.equal(main.webkitPresentationMode, 'picture-in-picture');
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
