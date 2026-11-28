// Проверка проекта без Roblox Studio.
//  1) Компилирует каждый .luau настоящим компилятором Luau (синтаксические ошибки).
//  2) Сверяет имена классов, сервисов, Enum и методов с описанием API Roblox
//     (@rbxts/types — сгенерировано из официального дампа API).
//  3) Ищет устаревшие (deprecated) методы.
//  4) Запускает юнит-тесты из tests/ внутри виртуальной машины Luau.
//
// Запуск:  node tools/check.mjs   (нужны npm-пакеты @luau-rs/luau и @rbxts/types)
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative, dirname } from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const toolsDir = process.env.BUREAU_TOOLS || root;
const nm = join(toolsDir, 'node_modules');
const { Lua } = await import(pathToFileURL(join(nm, '@luau-rs/luau/dist/direct-api.js')).href);
const typesDir = join(nm, '@rbxts/types/include/generated');

function walk(dir) {
  const out = [];
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) out.push(...walk(p));
    else if (p.endsWith('.luau')) out.push(p);
  }
  return out;
}

const files = walk(join(root, 'src'));
let errors = 0;
let warnings = 0;
const lua = await Lua.create({});

// 1. Компиляция
for (const f of files) {
  try {
    lua.compile(readFileSync(f, 'utf8'));
  } catch (e) {
    errors++;
    console.log(`ОШИБКА компиляции ${relative(root, f)}: ${e.message}`);
  }
}
console.log(`Компиляция: ${files.length} файлов, ошибок: ${errors}`);

// 2. Справочник API
const api = readFileSync(join(typesDir, 'None.d.ts'), 'utf8') + readFileSync(join(typesDir, 'PluginSecurity.d.ts'), 'utf8');
const enums = readFileSync(join(typesDir, 'enums.d.ts'), 'utf8');
const classes = new Set([...api.matchAll(/^interface (\w+)(?:<[^\n]*?>)? extends/gm)].map((m) => m[1]));
const extraTypes = readdirSync(join(typesDir, '..')).filter((n) => n.endsWith('.d.ts')).map((n) => readFileSync(join(typesDir, '..', n), 'utf8')).join('\n');
const members = new Set([...(api + extraTypes).matchAll(/^\s+(?:readonly )?(\w+)\??[(:<]/gm)].map((m) => m[1]));
const enumItems = new Map();
for (const m of enums.matchAll(/export namespace (\w+) \{([\s\S]*?)\n    \}/g)) {
  enumItems.set(m[1], new Set([...m[2].matchAll(/Name: "(\w+)"/g)].map((x) => x[1])));
}
// Устаревшие члены: комментарий с @deprecated прямо перед объявлением
const deprecated = new Set();
{
  const lines = api.split('\n');
  let inComment = false, dep = false;
  for (const line of lines) {
    if (line.includes('/**')) { inComment = true; dep = false; }
    if (inComment && line.includes('@deprecated')) dep = true;
    if (line.includes('*/')) { inComment = false; continue; }
    if (!inComment) {
      const m = line.match(/^\s+(?:readonly )?(\w+)[(:?]/);
      if (m && dep && !m[1].startsWith('_nominal')) deprecated.add(m[1]);
      if (m) dep = false;
    }
  }
}
// Наши собственные методы (объявленные в проекте) не проверяем по API
const own = new Set();
for (const f of files) {
  const s = readFileSync(f, 'utf8');
  for (const m of s.matchAll(/function\s+[\w.]+[:.](\w+)\s*\(/g)) own.add(m[1]);
  for (const m of s.matchAll(/(\w+)\s*=\s*function/g)) own.add(m[1]);
}
const allowedDeprecated = new Set(['CreateHumanoidModelFromDescription']); // запасной вызов после нового API

let apiProblems = 0;
for (const f of files) {
  const s = readFileSync(f, 'utf8').replace(/--\[\[[\s\S]*?\]\]/g, '').replace(/--[^\n]*/g, '');
  const rel = relative(root, f);
  for (const m of s.matchAll(/Instance\.new\("(\w+)"\)/g)) {
    if (!classes.has(m[1])) { apiProblems++; console.log(`API ${rel}: неизвестный класс ${m[1]}`); }
  }
  for (const m of s.matchAll(/GetService\("(\w+)"\)/g)) {
    if (!classes.has(m[1])) { apiProblems++; console.log(`API ${rel}: неизвестный сервис ${m[1]}`); }
  }
  for (const m of s.matchAll(/Enum\.(\w+)\.(\w+)/g)) {
    const items = enumItems.get(m[1]);
    if (!items) { apiProblems++; console.log(`API ${rel}: неизвестный Enum.${m[1]}`); }
    else if (!items.has(m[2])) { apiProblems++; console.log(`API ${rel}: нет значения Enum.${m[1]}.${m[2]}`); }
  }
  for (const m of s.matchAll(/:(\w+)\(/g)) {
    const name = m[1];
    if (own.has(name)) continue;
    if (!members.has(name)) { apiProblems++; console.log(`API ${rel}: неизвестный метод :${name}()`); }
    else if (deprecated.has(name) && !allowedDeprecated.has(name)) { warnings++; console.log(`УСТАРЕЛО ${rel}: :${name}()`); }
  }
  for (const m of s.matchAll(/\.(\w+):Connect\(/g)) {
    if (!members.has(m[1])) { apiProblems++; console.log(`API ${rel}: неизвестное событие .${m[1]}`); }
  }
}
errors += apiProblems;
console.log(`Проверка API: проблем ${apiProblems}, предупреждений ${warnings}`);

// 4. Юнит-тесты
const testsDir = join(root, 'tests');
const testFiles = readdirSync(testsDir).filter((n) => n.endsWith('.spec.luau'));
const prelude = readFileSync(join(testsDir, 'prelude.luau'), 'utf8');
let failed = 0, passed = 0;
for (const t of testFiles) {
  const env = await Lua.create({});
  env.globals.set('__readSource', env.createFunction((path) => readFileSync(join(root, String(path)), 'utf8')));
  env.globals.set('__load', env.createFunction((src, name) => env.load(String(src), { name: String(name) })));
  try {
    const result = env.execute(prelude + '\n' + readFileSync(join(testsDir, t), 'utf8') + '\nreturn __report()', { name: t });
    const [p, fl, log] = result;
    passed += p; failed += fl;
    console.log(`${t}: пройдено ${p}, упало ${fl}`);
    if (fl > 0) console.log(log);
  } catch (e) {
    failed++;
    console.log(`${t}: ОШИБКА ${e.message}`);
  }
}
console.log(`Тесты: пройдено ${passed}, упало ${failed}`);
errors += failed;
process.exit(errors > 0 ? 1 : 0);
