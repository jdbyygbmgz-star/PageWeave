// Build one local HTML file. The browser needs no network or server.
import {homedir} from "node:os";
import {join} from "node:path";
import {readFileSync,writeFileSync} from 'node:fs';
import {annual} from './compare.js';
const read = path => readFileSync(new URL(path,import.meta.url),'utf8');
const source = read('_build/js/release/build/pageweave.js');
// Only expose the three expected identifiers from the local release build.
const tail = /export\s*\{([^{}]*)\}\s*;?\s*$/;
const names = new Map();
for (const part of (source.match(tail)?.[1] || '').split(',')) {
  const match=part.trim().match(/^([\w$]+)\s+as\s+([\w$]+)$/);
  if (!match) throw Error('Unexpected MoonBit export. Check the JS release build.');
  names.set(match[2],match[1]);
}
const bindings=['align_json','decode_csv','encode_csv'].map(key=>{
  if(!names.has(key))throw Error('Missing export '+key);
  return key+':'+names.get(key);
});
const compiled = source.replace(tail,()=> 'return {'+bindings.join(',')+'};');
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
  .replace('/*OFFLINE*/',()=>read('offline.js').replace(/^export function /gm,'function '))
  .replace('/*MOONBIT*/',()=>compiled)
  .replace('/*EXAMPLES*/{}',()=>JSON.stringify(cases).replaceAll('<','\\u003c'));
writeFileSync(process.argv[2] || 'pageweave-offline.html',html);
