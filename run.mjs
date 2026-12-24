// CLI for the MoonBit build. No network access or runtime dependencies.
import { readFileSync } from 'node:fs';
import { align_json } from './_build/js/debug/build/pageweave.js';

const file = process.argv[2] || 'warehouse.json';
try {
  const output = JSON.parse(align_json(readFileSync(file === '-' ? 0 : file, 'utf8')));
  if (output.error) {
    console.error('Invalid input. Check fields, pages, and string-valued cells.');
    process.exitCode = 2;
  } else {
    const held = output.review.filter(row => row.row > 1).length;
    const flaggedHeaders = output.review.length - held;
    console.error(`Accepted: ${output.records.length} | Held rows: ${held} | Flagged headers: ${flaggedHeaders}`);
    console.log(JSON.stringify(output, null, 2));
    if (process.argv.includes('--strict') && output.review.length) process.exitCode = 1;
  }
} catch (err) {
  console.error(err.message);
  process.exitCode = 2;
}
