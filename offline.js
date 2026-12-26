// Shared by the standalone builder and Node tests. No DOM or file access.
export function sheetText(rows) {
  return rows.map(row=>row.map(v=>
    !v || /["\r\n\t]/.test(v) ? '"'+v.replaceAll('"','""')+'"' : v
  ).join('\t')).join('\n');
}

export function csvSheet(bytes, fileName, decode) {
  let text;
  try { text = new TextDecoder('utf-8',{fatal:true,ignoreBOM:true}).decode(bytes) }
  catch { throw Error(fileName+' 不是有效的 UTF-8 文件，请先另存为 CSV UTF-8。') }
  if(text.includes('\0'))throw Error(fileName+' 包含空字符，请检查文件编码。');
  const parsed=JSON.parse(decode(text));
  if(parsed.error)throw Error(fileName+' 第 '+parsed.row+' 行第 '+parsed.column+' 列引号不符合 CSV 格式。');
  if(!parsed.rows.length)throw Error(fileName+' 没有表头。');
  return sheetText(parsed.rows);
}

// Keep the data unchanged. Block spreadsheet-formula cells instead of adding
// apostrophes which could silently change an identifier. Signed numbers are safe.
export function formulaLike(v) {
  return /^[\s\u0000-\u001f]*[=+@＝＋＠－-]/u.test(v) && !/^[+-]\d+(?:\.\d+)?$/.test(v);
}

export function spreadsheetCsv(rows,encode) {
  for(const [i,row] of rows.entries()){
    const bad=row.findIndex(formulaLike);
    if(bad>=0)throw Error('导出第 '+(i+1)+' 行第 '+(bad+1)+' 列可能被当作公式。请保存 JSON 保留原文。');
  }
  const result=JSON.parse(encode(JSON.stringify(rows)));
  if(result.error)throw Error('无法导出，请检查单元格类型。');
  return '\uFEFF'+result.text;
}

export function makeCsvRows(input,output,names,review,labels){
  if(!review)return [input.fields.map(f=>f.name),
    ...output.records.map(r=>r.cells.map(c=>c?.text??''))];
  return [['来源文件','页','行','原因','原始内容（JSON）'],
    ...output.review.map(r=>[names[r.page-1]||'',String(r.page),String(r.row),
      labels[r.reason]||r.reason,JSON.stringify(r.original)])];
}

// Spreadsheet clipboard text. Keep trailing tabs, leading zeros and quoted line breaks.
// Offsets index the textarea value, whose line endings have been normalized to LF.
export function parse(text,page) {
  const rows=[], spans=[];
  let row=[],value='',quoted=false,closed=false,begin=0;
  const bad=()=>{throw Error('第 '+page+' 页第 '+(rows.length+1)+' 行的引号未配对，请核对原文。')};
  for(let i=0;i<=text.length;i++){
    const ch=text[i];
    if(quoted){
      if(ch===undefined) bad();
      if(ch!=='"') value+=ch;
      else if(text[i+1]==='"'){value+='"';i++}
      else {quoted=false;closed=true}
    }else if(ch==='\t'||ch==='\n'||ch===undefined){
      if(ch===undefined&&begin===i) break;
      row.push(value);value='';closed=false;
      if(ch!=='\t'){rows.push(row);spans.push([begin,i]);row=[];begin=i+1}
    }else if(closed) bad();
    else if(ch==='"'&&!value) quoted=true;
    else value+=ch;
  }
  return {rows,spans};
}

// Templates describe the expected schema, never the contents of a sheet.
// Strict keys prevent a report or unrelated JSON from being treated as a rule file.
export function readTemplate(data) {
  const fail=()=>{throw Error('规则模板格式不正确，原设置未变。')};
  const exact=(obj,keys)=>obj&&typeof obj==='object'&&!Array.isArray(obj)&&
    Object.keys(obj).length===keys.length&&keys.every(k=>Object.hasOwn(obj,k));
  const name=v=>typeof v==='string'&&v.trim().length>0;
  if(!exact(data,['format','columns','aliases','marker'])||
      data.format!=='pageweave.rules/1'||!Array.isArray(data.columns)||!data.columns.length||
      !data.columns.every(name)||new Set(data.columns).size!==data.columns.length||!Array.isArray(data.aliases))fail();
  const columns=data.columns.slice(), aliases=new Map();
  for(const entry of data.aliases){
    if(!Array.isArray(entry)||entry.length!==2)fail();
    const [from,to]=entry;
    if(!name(from)||columns.includes(from)||aliases.has(from)||!columns.includes(to))fail();
    aliases.set(from,to);
  }
  const rule=data.marker;
  if(rule!==null&&(!exact(rule,['field','value'])||!columns.includes(rule.field)||!name(rule.value)))fail();
  return {columns,aliases,enabled:!!rule,key:rule?.field||columns[0],marker:rule?.value||'合计'};
}

export function makeTemplate(columns,state){
  const data={format:'pageweave.rules/1',columns,aliases:[...state.aliases].filter(([,to])=>to),
    marker:state.enabled?{field:state.key,value:state.marker}:null};
  readTemplate(data);
  return data;
}

// A report must reconcile against the input, never against its own row count.
// Repeated rows remain part of accepted counts and have separate advisory links.
export function auditView(pages, output, files) {
  const matches=new Map();
  for(const match of output.duplicates||[]){
    if(!matches.has(match.page))matches.set(match.page,[]);
    matches.get(match.page).push(match);
  }
  const source=pages.map((p,i)=>{
    const count=output.audit[p.number];
    if(!count||p.rows.length!==count.accepted+count.held)
      throw Error('第 '+p.number+' 页的输入与输出行数不符，已暂停导出。');
    return {number:p.number,file:files[i]||'',rows:p.rows.length,...count,
      matches:matches.get(p.number)||[]};
  });
  const sum=key=>source.reduce((n,p)=>n+p[key],0);
  if(sum('accepted')!==output.records.length||sum('held')+sum('headers')!==output.review.length)
    throw Error('明细与待核统计不一致，已暂停导出。');
  return {source,rows:sum('rows'),held:sum('held'),headers:sum('headers')};
}
