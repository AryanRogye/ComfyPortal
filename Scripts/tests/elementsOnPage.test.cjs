const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname, '../../Shared/Features/WebKit/Javascript/elementsOnPage.js'), 'utf8');

function install(kind, initialText) {
    class HTMLInputElement extends EventTarget {
        #value = initialText;
        get value() { return this.#value; }
        set value(value) { this.#value = value; }
        focus() { document.activeElement = this; }
    }
    class HTMLTextAreaElement extends EventTarget {}
    class ClipboardEvent extends Event {
        constructor(type, options) {
            super(type, options);
            this.clipboardData = options.clipboardData;
        }
    }

    const element = kind === 'input' ? new HTMLInputElement() : new EventTarget();
    const document = new EventTarget();
    let selection;
    let editorSelection;
    Object.assign(document, {
        querySelector: () => null,
        getElementById: (id) => id === 'editor' ? element : null,
        getSelection: () => ({
            removeAllRanges() { selection = null; },
            addRange(range) { selection = range; }
        }),
        createRange: () => ({
            collapsed: true,
            selectNodeContents(target) { this.collapsed = target.textContent === ''; },
            collapse() { this.collapsed = true; }
        }),
        execCommand(command, _, text = '') {
            assert.ok(command === 'insertText' || command === 'delete');
            element.textContent = selection.collapsed ? element.textContent + text : text;
            return true;
        }
    });

    if (kind !== 'input') {
        Object.assign(element, {
            ownerDocument: document,
            isContentEditable: true,
            textContent: initialText,
            focus() { document.activeElement = this; }
        });
        Object.defineProperty(element, 'innerText', { get: () => element.textContent || '\n' });
    }
    if (kind === 'rich') {
        document.addEventListener('selectionchange', () => { editorSelection = selection; });
        element.addEventListener('paste', (event) => {
            const text = event.clipboardData.get('text/plain');
            element.textContent = editorSelection.collapsed ? element.textContent + text : text;
            event.preventDefault();
        });
    }

    const window = {};
    vm.runInNewContext(source, {
        window, document, HTMLInputElement, HTMLTextAreaElement, Event, ClipboardEvent,
        CSS: { escape: (value) => value }, DataTransfer: class extends Map { setData(type, text) { this.set(type, text); } }
    });
    return {
        element,
        type: (text, clearFirst) => window.comfyTypeIntoElement('editor', text, clearFirst, false)
    };
}

test('rich-text paste uses the updated selection to append and replace', () => {
    const { type, element } = install('rich', 'draft');
    assert.equal(type(' more', false).value, 'draft more');
    assert.equal(type('new draft', true).value, 'new draft');
    assert.equal(type('', true).value, '');
    assert.equal(element.textContent, '');
});

test('plain contenteditable uses native insertion when no paste handler takes over', () => {
    const { type, element } = install('editable', 'draft');
    assert.equal(type('replacement', true).value, 'replacement');
    assert.equal(type(' added', false).value, 'replacement added');
    assert.equal(element.textContent, 'replacement added');
});

test('native input typing still emits input and change events with the new value', () => {
    const { type, element } = install('input', 'draft');
    const events = [];
    element.addEventListener('input', () => events.push(['input', element.value]));
    element.addEventListener('change', () => events.push(['change', element.value]));
    assert.equal(type(' added', false).value, 'draft added');
    assert.deepEqual(events, [['input', 'draft added'], ['change', 'draft added']]);
});
