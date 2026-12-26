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
