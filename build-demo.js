// Build one local HTML file. The browser needs no network or server.
import {homedir} from "node:os";
import {join} from "node:path";
import {readFileSync,writeFileSync} from 'node:fs';
import {annual} from './compare.js';
const read = path => readFileSync(new URL(path,import.meta.url),'utf8');
const source = read('_build/js/release/build/pageweave.js');
const tail = /export\s*\{\s*([\w$]+)\s+as\s+align_json\s*\}\s*;?\s*$/;
if (!tail.test(source)) throw Error('Unexpected MoonBit export. Check the JS release build.');
const compiled = source.replace(tail,'return $1;');
if (/<\/script/i.test(compiled)) throw Error('Unsafe inline script terminator');
const cases = {annual};
for (const id of ['warehouse','orders','statement']) {
  const {fields,pages} = JSON.parse(read(id+'.json'));
  cases[id] = {fields,pages};
}
const core = join(process.env.MOON_HOME || join(homedir(),".moon"),"lib","core");
const legal = [read("LICENSE"),"MoonBit core · Apache-2.0",...["LICENSE","NOTICE"].map(k=>readFileSync(join(core,k),"utf8"))].join("\n\n");
const html = read('demo.template.html')
  .replace("<!--LICENSES-->",()=>legal.replaceAll("&","&amp;").replaceAll("<","&lt;"))
  .replace('/*MOONBIT*/',()=>compiled)
  .replace('/*EXAMPLES*/{}',()=>JSON.stringify(cases).replaceAll('<','\\u003c'));
writeFileSync(process.argv[2] || 'pageweave-offline.html',html);
