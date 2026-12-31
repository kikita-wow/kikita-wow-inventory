// Install fengari and luaparse, or set NODE_PATH to their node_modules directory.
const fs = require('fs');
const path = require('path');
const parse = require('luaparse');
const { lua, lauxlib, lualib, to_luastring } = require('fengari');

const repo = path.resolve(__dirname, '..');
const addon = path.join(repo, 'KikitaWoWInventory');
const toc = fs.readFileSync(path.join(addon, 'KikitaWoWInventory.toc'), 'utf8');
if (!toc.includes('## Interface: 30300')) throw Error('Incorrect interface version');
for (const line of toc.split(/\r?\n/)) {
    const file = line.trim().replaceAll('\\', '/');
    if (!file || file.startsWith('#')) continue;
    const full = path.join(addon, file);
    if (!fs.existsSync(full)) throw Error('Missing TOC file: ' + file);
    if (file.endsWith('.lua')) parse.parse(fs.readFileSync(full, 'utf8'), { luaVersion: '5.1' });
}
for (const name of ['sort', 'inventory', 'settings', 'native-ui', 'schema-editor']) {
    const source = fs.readFileSync(path.join(__dirname, name + '.lua'), 'utf8');
    parse.parse(source, { luaVersion: '5.1' });
    const L = lauxlib.luaL_newstate();
    lualib.luaL_openlibs(L);
    const root = addon.replaceAll('\\', '/') + '/';
    const setup = 'unpack=unpack or table.unpack; arg={[1]=' + JSON.stringify(root) + '}\n';
    if (lauxlib.luaL_dostring(L, to_luastring(setup + source)) !== lua.LUA_OK) {
        throw Error(name + ': ' + lua.lua_tojsstring(L, -1));
    }
}
console.log('PASS: TOC, Lua 5.1 syntax and all Inventory tests');
