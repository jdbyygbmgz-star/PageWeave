// Run with Node.js 22.12+ after "moon build --target js --release".
// Independent oracle for the annual case in verify.mjs, with two controls.
import assert from 'node:assert/strict';
import {align_json} from './_build/js/release/build/pageweave.js';

const fields = [
  {name:'编号', aliases:['货号'], required:true},
  {name:'金额分', aliases:[], required:true}
];
const truth = new Map(), pages = [];
let correctTotal = 0n, positionErrors = 0;
for (let month = 1; month <= 12; month++) {
  const order = (id, cents) => month % 2 ? [id,cents] : [cents,id];
  const header = order(month % 3 ? '编号' : '货号','金额分');
  const rows = [];
  let subtotal = 0n;
  for (let i = 0; i < 100; i++) {
    if (i === 50) rows.push([...header]);
    const id = String(i).padStart(6,'0'), cents = String(100 * month + i);
    const row = order(id,cents);
    truth.set(month + '/' + (rows.length + 2),[id,cents]);
    if (row[0] !== id || row[1] !== cents) positionErrors++;
    rows.push(row);
    subtotal += BigInt(cents);
  }
  correctTotal += subtotal;
  rows.push(order('合计',String(subtotal)));
  pages.push({number:month,header,rows});
}
assert.equal(positionErrors,600);
assert.equal(correctTotal,839400n);
console.log('Position-only on 1200 known detail rows: %d misaligned.',positionErrors);
for (const enabled of [false,true]) {
  const markers = enabled ? [{field:'编号',value:'合计'}] : [];
  const {records,review} = JSON.parse(align_json(JSON.stringify({fields,pages,markers})));
  const remaining = new Map(truth), used = new Set();
  function take(r) {
    const key = r.page + '/' + r.row;
    assert(!used.has(key));
    used.add(key);
    return key;
  }
  let total = 0n;
  for (const r of records) {
    const key = take(r), expected = remaining.get(key);
    const page = pages[r.page-1];
    if (expected) {
      assert.deepEqual(r.cells.map(c => c.text),expected);
      remaining.delete(key);
    } else {
      assert(!enabled && r.row === 103 && r.cells[0].text === '合计');
    }
    r.cells.forEach((c,i) => {
      assert.equal(c.column,r.page % 2 ? i+1 : 2-i);
      assert.equal(c.text,page.rows[r.row-2][c.column-1]);
    });
    total += BigInt(r.cells[1].text);
  }
  for (const r of review) {
    take(r);
    assert(r.row === 52 || (enabled && r.row === 103));
    assert.equal(r.reason,r.row === 52 ? 'possible_header' : 'review_marker');
    assert.deepEqual(r.original,pages[r.page-1].rows[r.row-2]);
  }
  assert.equal(remaining.size,0);
  assert.equal(used.size,1224);
  assert.equal(records.length,enabled ? 1200 : 1212);
  assert.equal(review.length,enabled ? 24 : 12);
  assert.equal(total,enabled ? correctTotal : 2n * correctTotal);
  console.log('Marker %s: %d accepted, %d held, %s cents.', enabled ? 'on' : 'off',records.length,review.length,String(total));
}

// The offline demo uses this very same dataset.
export const annual = {fields,pages,markers:[{field:'编号',value:'合计'}]};
