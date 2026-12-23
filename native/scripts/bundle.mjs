// Joins native/src into the two files Qt 5's engine loads. That engine has no
// ES modules in QML, so each module becomes a function that returns its exports,
// in the order they are needed. No dependency, and it only knows the few forms
// of import and export these sources use: anything else stops the build.
//
//   node native/scripts/bundle.mjs

import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const native = join(dirname(fileURLToPath(import.meta.url)), '..');

const names = (list) => list.split(',').map((s) => s.trim()).filter(Boolean).map((s) => { const [from, to] = s.split(/\s+as\s+/); return { from, to: to || from }; });

export function bundle(entry) {
  const done = new Map();
  const open = new Set();
  const parts = [];
  const add = (file) => {
    if (done.has(file)) return done.get(file);
    if (open.has(file)) throw new Error(`Modules import each other in a circle at ${file}`);
    open.add(file);
    const out = [];
    const exported = [];
    let code = readFileSync(file, 'utf8');
    const need = (spec) => add(join(dirname(file), spec));
    code = code.replace(/^import\s+(?:([\w$]+)\s*,?\s*)?(?:\{([^}]*)\}\s*)?from\s+'([^']+)';?[ \t]*$/gm, (_, whole, some, spec) => {
      const id = need(spec);
      if (whole) out.push(`var ${whole} = ${id}.default;`);
      names(some || '').forEach((n) => out.push(`var ${n.to} = ${id}.${n.from};`));
      return '';
    });
    code = code.replace(/^export\s+\{([^}]*)\}(?:\s*from\s+'([^']+)')?;?[ \t]*$/gm, (_, some, spec) => {
      const id = spec && need(spec);
      names(some).forEach((n) => exported.push(`${n.to}: ${id ? `${id}.${n.from}` : n.from}`));
      return '';
    });
    code = code.replace(/^export\s+default\s+/gm, () => { exported.push('default: DEFAULT'); return 'var DEFAULT = '; });
    code = code.replace(/^export\s+(const|let|var|function|class)\s+([\w$]+)/gm, (_, kind, name) => { exported.push(`${name}: ${name}`); return `${kind} ${name}`; });
    const left = /^\s*(import|export)\b.*/m.exec(code);
    if (left) throw new Error(`${file}: this bundler does not know "${left[0]}"`);
    const id = 'M' + done.size;
    parts.push(`// ${relative(join(native, '..'), file)}\nvar ${id} = (function () {\n${out.join('\n')}\n${code.trim()}\nreturn { ${exported.join(', ')} };\n})();\n`);
    done.set(file, id);
    open.delete(file);
    return id;
  };
  const id = add(entry);
  return { code: parts.join('\n'), id };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const app = bundle(join(native, 'src/index.mjs'));
  writeFileSync(join(native, 'build/nooz.js'), `.pragma library\n${app.code}\nvar Nooz = ${app.id};\n`);
  writeFileSync(join(native, 'build/worker.js'), bundle(join(native, 'src/worker.mjs')).code);
  console.log('build/nooz.js, build/worker.js');
}
