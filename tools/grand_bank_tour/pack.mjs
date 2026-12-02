import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import { rolldown } from 'rolldown';

const [dataDir, output] = process.argv.slice(2);
if (!dataDir || !output) throw new Error('Usage: node pack.mjs EXPORTED_DATA_DIR OUTPUT.html');
const read = name => readFile(new URL(name, import.meta.url), 'utf8');
const require = createRequire(import.meta.url);
const license = await readFile(require.resolve('three').replace(/build[\\/]three\.cjs$/, 'LICENSE'), 'utf8');
// fileURLToPath, not .pathname: on Windows .pathname is "/D:/...", which isn't a path.
const build = await rolldown({ input: fileURLToPath(new URL('tour.js', import.meta.url)) });
const bundle = await build.generate({ format: 'es', codeSplitting: false });
await build.close();

const encodedMap = (await readFile(join(dataDir, 'bank.glb'))).toString('base64');
const layout = await readFile(join(dataDir, 'bank.json'), 'utf8');
const html = (await read('index.html'))
  .replace('__GLB__', () => encodedMap)
  .replace('__LAYOUT__', () => layout.replaceAll('<', '\\u003c'))
  .replace('__SCRIPT__', () => bundle.output[0].code.replace(/<\/script/gi, '<\\/script'));
await writeFile(output, html + '\n<!-- Three.js license\n' + license + '\n-->\n');
