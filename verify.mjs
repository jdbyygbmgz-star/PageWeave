// Black-box contract tests. The fixture expectations are independent of align_json.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { align_json } from './_build/js/debug/build/pageweave.js';
const fixture = name => JSON.parse(readFileSync(new URL(name + '.json', import.meta.url), 'utf8'));
const run = x => JSON.parse(align_json(JSON.stringify(x)));

function audit(input, output) {
  const pages = new Map(input.pages.map(p => [p.number, p]));
  const positions = new Set();
  const mark = (page, row) => {
    const id = page + '/' + row;
    assert(!positions.has(id), 'duplicate output at ' + id);
    positions.add(id);
  };
  for (const {page, row, cells} of output.records) {
    mark(page, row);
    const source = pages.get(page);
    assert.equal(cells.length, input.fields.length);
    cells.forEach((cell,i) => {
      const field = input.fields[i];
      const spellings = [field.name, ...field.aliases];
      if (cell === null) {
        assert(!field.required && !source.header.some(h => spellings.includes(h)));
      } else {
        assert(spellings.includes(source.header[cell.column - 1]));
        assert.equal(cell.text, source.rows[row - 2][cell.column - 1]);
      }
    });
  }
  for (const {page,row,original} of output.review) {
    const src = pages.get(page);
    if (row > 1) mark(page,row);
    assert.deepEqual(original, row === 1 ? src.header : src.rows[row-2]);
  }
  for (const p of input.pages) p.rows.forEach((_, i) => assert(positions.has(p.number + '/' + (i+2))));
  assert.equal(positions.size, input.pages.reduce((n,p) => n + p.rows.length, 0));
}

const original = fixture('warehouse');
const got = run(original);
audit(original, got);
assert.deepEqual(got.records.map(r => ({...r, cells:r.cells.map(c => c && [c.text,c.column])})),original.expected.records);
assert.deepEqual(got.review.map(({original,...r}) => r),original.expected.review);
const orders = fixture('orders'), statement = fixture('statement');
for (const input of [orders, statement]) {
  const aligned = run(input);
  audit(input,aligned);
  assert.equal(aligned.records.length,3);
  assert.equal(aligned.review[0].reason,'unknown_label');
}
assert.equal(run(orders).records[2].cells[0].text,'9007199254740993');
assert.equal(run(statement).records[2].cells[1],null);
assert.equal(run(statement).records[2].cells[2].text,'12.10');
assert.deepEqual(JSON.parse(align_json('{')), {error:'invalid_input'});

// Twelve months with changing column order, duplicated headings and subtotals.
// Values are strings of integer cents; the oracle sums only the detail rows.
const annual = {
  fields:[{name:'编号',aliases:['货号'],required:true},{name:'金额分',aliases:[],required:true}],
  markers:[{field:'编号',value:'合计'}], pages:[]
};
let expectedCents = 0n;
for (let month = 1; month <= 12; month++) {
  const order = (key, amount) => month % 2 ? [key,amount] : [amount,key];
  const header = order(month % 3 ? '编号' : '货号', '金额分');
  let subtotal = 0n;
  const rows = Array.from({length:100},(_,i) => {
    const amount = BigInt(100 * month + i);
    subtotal += amount;
    return order(String(i).padStart(6,'0'), String(amount));
  });
  expectedCents += subtotal;
  rows.splice(50,0,header.slice());
  rows.push(order('合计',String(subtotal)));
  annual.pages.push({number:month,header,rows});
}
const result = run(annual);
audit(annual,result);
assert.equal(result.records.length,1200);
assert.equal(result.review.filter(r => r.reason === 'possible_header').length,12);
assert.equal(result.review.filter(r => r.reason === 'review_marker').length,12);
assert.equal(result.records.reduce((s,r) => s + BigInt(r.cells[1].text), 0n),expectedCents);
console.log('OK: 3 fixtures, malformed input, 12 months, 1200 accepted + 24 held, ' + expectedCents + ' cents.');

const audited = run({...original, audit:true});
assert(!('audit' in got));
for (const p of original.pages) {
  const {accepted,held}=audited.audit[p.number];
  assert.equal(accepted+held,p.rows.length);
}
assert.deepEqual(audited.audit['3'],{
  accepted:0,held:1,headers:1,reasons:{duplicate_field:1,blocked_by_header:1}
});

const copied = run({...orders, duplicates:true, pages:[
  ...orders.pages, {...orders.pages[0],number:7}
]});
assert.equal(copied.records.length,5);
assert.deepEqual(copied.duplicates, [2,3].map(row=>({page:7,row,first_page:1,first_row:row})));
assert(!('duplicates' in got));

const calendar = run({
  fields:[{name:"日期",aliases:["交易日"],required:true}],
  pages:[{number:1,header:["交易日"],rows:[["2024-02-29"],["2023-02-29"],[""]]}],
  checks:[{field:"日期",kind:"date"},{field:"日期",kind:"nonblank"}],audit:true
});
assert.equal(calendar.records[0].cells[0].text,"2024-02-29");
assert.deepEqual(calendar.audit['1'].reasons,{invalid_date:1,empty_value:1});
assert.deepEqual(calendar.review.map(r=>r.row),[3,4]);

import {decode_csv, encode_csv} from './_build/js/debug/build/pageweave.js';
const tricky = ['','0014','a,b','"quoted"','a\nb','a\rb','\t','😄','中文','"','\uFEFF','a\r\nb'];
const roundtrip = tricky.flatMap(a=>tricky.map(b=>[a,b,a+b,'']));
const csv = JSON.parse(encode_csv(JSON.stringify(roundtrip))).text;
assert.deepEqual(JSON.parse(decode_csv(csv)).rows,roundtrip);
assert.deepEqual(JSON.parse(decode_csv('a,b\n1,"bad')),{row:2,column:2,error:'unclosed_quote'});
assert.equal(JSON.parse(encode_csv('[[42]]')).error,'invalid_input');
console.log('OK: 144 CSV round-trips and malformed input checks.');
