const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

test('reader reinjection preserves the installed function', () => {
    const source = fs.readFileSync(path.join(__dirname, '../../Shared/Features/WebKit/Javascript/reader.js'), 'utf8');
    const context = vm.createContext({});
    vm.runInContext('globalThis.window = globalThis', context);
    vm.runInContext(source, context);
    const reader = context.tuckReader;
    assert.equal(typeof reader, 'function');
    vm.runInContext(source, context);
    assert.equal(context.tuckReader, reader);
});
