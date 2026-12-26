import assert from 'node:assert/strict';
import {csvSheet,parse,spreadsheetCsv,makeCsvRows} from './offline.js';
import {decode_csv,encode_csv,align_json} from './_build/js/release/build/pageweave.js';
const bytes=s=>new TextEncoder().encode(s);
const rows=[['编号','备注'],['0012','第一行\r\n第二行'],['0008','"a,b"\tx'],['-1.20',''],['']];
const text=spreadsheetCsv(rows,encode_csv);
assert.deepEqual(parse(csvSheet(bytes(text),'test.csv',decode_csv),1).rows,rows);
assert.throws(()=>csvSheet(Uint8Array.of(255),'bad.csv',decode_csv),/UTF-8/);
assert.throws(()=>csvSheet(bytes('a,b\n1,"bad'),'bad.csv',decode_csv),/第 2 行第 2 列/);
assert.throws(()=>csvSheet(new Uint8Array(),'empty.csv',decode_csv),/没有表头/);
for(const v of ['=1+2','\t=1',' +SUM(A1)','@bad','-3+4','＝1']){
  assert.throws(()=>spreadsheetCsv([[v]],encode_csv),/公式/);
}
const input={
  fields:[{name:'编号',aliases:['货号'],required:true},{name:'备注',aliases:[],required:true}],
  pages:[{number:1,header:rows[0],rows:rows.slice(1)}]
};
const result=JSON.parse(align_json(JSON.stringify(input)));
assert.deepEqual(makeCsvRows(input,result,['a.csv'],false,{}),rows.slice(0,4));
assert.deepEqual(makeCsvRows(input,result,['a.csv'],true,{})[1],['a.csv','1','5','wrong_width','[""]']);
console.log('OK: CSV bytes, clipboard conversion, file names and spreadsheet-safe export.');

import {readTemplate,makeTemplate} from './offline.js';
const settings={aliases:new Map([['货号','编号']]),enabled:true,key:'编号',marker:'合计',
  files:['do-not-save.csv'],sheets:['sensitive contents']};
const saved=makeTemplate(['编号','金额'],settings);
assert(!JSON.stringify(saved).includes('sensitive')&&!JSON.stringify(saved).includes('do-not-save'));
const loaded=readTemplate(JSON.parse(JSON.stringify(saved)));
assert.equal(loaded.aliases.get('货号'),'编号');
assert.equal(loaded.key,'编号');
for(const altered of [{format:0},{columns:['编号','编号']},{aliases:[['金额','编号']]},
  {aliases:[['货号','编号'],['货号','金额']]},{marker:{field:'bad',value:'合计'}},{pages:[]}]){
  assert.throws(()=>readTemplate({...saved,...altered}),/模板/);
}
const fields=loaded.columns.map(name=>({name,required:true,
  aliases:[...loaded.aliases].filter(([,dest])=>dest===name).map(([k])=>k)}));
const batch=JSON.parse(align_json(JSON.stringify({fields,markers:[saved.marker],pages:[
  {number:1,header:['金额','货号'],rows:[['12','0014'],['12','合计']]},
  {number:2,header:['金额','货号','编号'],rows:[]},
  {number:3,header:['金额','货号','税'],rows:[]},
  {number:4,header:['金额'],rows:[]}
]})));
assert.equal(batch.records[0].cells[0].text,'0014');
assert.deepEqual(batch.review.map(r=>r.reason),['review_marker','duplicate_field','unknown_label','missing_required']);
console.log('OK: rules-only templates, unknown fields, reordered aliases, new, missing and conflicting columns.');

import {auditView} from './offline.js';
const importBatch={...input,audit:true,duplicates:true,pages:[
  ...input.pages,{number:2,header:['备注','货号'],rows:[['第一行\r\n第二行','0012']]},
  {number:3,header:['未知列'],rows:[['x']]}
]};
const report=JSON.parse(align_json(JSON.stringify(importBatch)));
const overview=auditView(importBatch.pages,report,['jan.csv','feb.csv','mar.csv']);
assert.deepEqual([overview.rows,overview.held,overview.headers],[6,2,1]);
assert.equal(overview.source[1].file,'feb.csv');
assert.deepEqual(overview.source[1].matches,[{page:2,row:2,first_page:1,first_row:2}]);
assert.equal(overview.source[2].reasons.unknown_label,1);
assert.equal(report.records.length,4);
assert.throws(()=>auditView(importBatch.pages,{...report,records:[]},[]),/统计不一致/);
report.audit['2'].accepted++;
assert.throws(()=>auditView(importBatch.pages,report,[]),/行数不符/);
console.log('OK: per-file reconciliation, duplicate links and inconsistent-output guards.');
