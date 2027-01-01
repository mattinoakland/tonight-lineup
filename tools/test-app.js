// Checks the Roku app's list logic without a TV: translates MainScene.brs's simple syntax to JavaScript and runs it on feed.json.
// Usage: node tools/test-app.js
const fs = require('fs'), path = require('path'), A = require('assert'), R = path.join(__dirname, '..');
const strip = l => { let q = false, o = ''; for (const c of l) { if (c === '"') q = !q; if (c === "'" && !q) break; o += c; } return o.trimEnd(); };
const ex = e => e.split(/("(?:[^"]|"")*")/).map((p, i) => i % 2 ? 'String.raw`' + p.slice(1, -1).replace(/""/g, '"') + '`' : p
  .replace(/<>/g, '!==').replace(/(^|[^<>=!])=(?!=)/g, '$1===').replace(/\bnot\b/g, '!').replace(/\band\b/g, '&&').replace(/\bor\b/g, '||')
  .replace(/\binvalid\b/g, 'undefined').replace(/\bmod\b/g, '%').replace(/(\w+(?:\.\w+)?) \\ (\d+)/g, 'Math.floor($1/$2)').replace(/\btype\(/g, 'typ(')).join('');
function st(l) {
  let m; l = l.trim();
  if (!l || /^print/.test(l)) return '';
  if (m = l.match(/^if (.*) then (.+?) else (.+)$/)) return `if(${ex(m[1])}){${st(m[2])}}else{${st(m[3])}}`;
  if (m = l.match(/^else if (.*) then$/)) return `}else if(${ex(m[1])}){`;
  if (m = l.match(/^if (.*?) then (.+)$/)) return `if(${ex(m[1])}){${st(m[2])}}`;
  if (m = l.match(/^if (.*) then$/)) return `if(${ex(m[1])}){`;
  if (l === 'else') return '}else{';
  if (/^end (if|for|while|sub|function)$/.test(l)) return '}';
  if (/^exit /.test(l)) return 'break';
  if (m = l.match(/^for each (\w+) in (.*)$/)) return `for(var ${m[1]} of each_(${ex(m[2])})){`;
  if (m = l.match(/^for (\w+) = (.*?) to (.*?)( step -1)?$/)) return m[4] ? `for(var ${m[1]}=${ex(m[2])};${m[1]}>=${ex(m[3])};${m[1]}--){` : `for(var ${m[1]}=${ex(m[2])},L_=${ex(m[3])};${m[1]}<=L_;${m[1]}++){`;
  if (m = l.match(/^while (.*)$/)) return `while(${ex(m[1])}){`;
  if (m = l.match(/^return ?(.*)$/)) return `return ${ex(m[1])}`;
  if (m = l.match(/^([\w.]+(?:\[[^=]*?\])?(?:\.\w+)*) = (.*)$/)) return (/^\w+$/.test(m[1]) ? 'var ' : '') + ex(m[1]) + '=' + ex(m[2]);
  return ex(l);
}
const depth = x => { x = x.replace(/"[^"]*"/g, ''); return (x.match(/[{(\[]/g) || []).length - (x.match(/[})\]]/g) || []).length; };
const lines = [];
for (const l of fs.readFileSync(R + '/roku/components/MainScene.brs', 'utf8').split('\n').map(strip)) {
  if (lines.length && depth(lines[lines.length - 1]) > 0) lines[lines.length - 1] += ' ' + l.trim(); else lines.push(l);
}
const fn = {}; let cur = null;
for (const l of lines) {
  const m = l.match(/^(?:sub|function) (\w+)\((.*?)\)(?: as \w+)?$/i);
  if (m) { cur = m[1]; fn[cur] = `function ${cur}(${m[2].split(',').map(a => a.trim().replace(/ as \w+/, '')).join(',')}){\n`; }
  else if (cur) { fn[cur] += st(l) + '\n'; if (/^end (sub|function)$/.test(l)) cur = null; }
}
for (const k in fn) new Function(fn[k]);   // every function must translate
const feed = JSON.parse(fs.readFileSync(R + '/feed.json', 'utf8'));
const hide = new Set(['todayNum', 'showToast', 'showMenu', 'addMark', 'init']);
const pre = `let TODAY='${new Date(feed.generatedAt).toLocaleDateString('en-CA', { timeZone: 'America/Los_Angeles' })}';const reg={};
const typ=v=>v===undefined?'Invalid':Array.isArray(v)?'roArray':typeof v=='object'?'roAssociativeArray':typeof v=='string'?'String':typeof v=='number'?'Integer':'Boolean';
const each_=v=>Array.isArray(v)?[...v]:Object.keys(v);const Instr=(i,t,x)=>t.indexOf(x,i-1)+1,Mid=(t,a,n)=>n===undefined?t.slice(a-1):t.slice(a-1,a-1+n),Left=(t,n)=>t.slice(0,n),Len=t=>t.length,Val=x=>parseFloat(x)||0,Int=Math.floor,UCase=t=>t.toUpperCase(),FormatJson=JSON.stringify,ParseJson=JSON.parse;
const def=(o,n,f)=>Object.defineProperty(o,n,{value:f,enumerable:false,writable:true,configurable:true});
def(Array.prototype,'Push',function(x){this.push(x)});def(Array.prototype,'Count',function(){return this.length});
def(Object.prototype,'DoesExist',function(k){return Object.keys(this).includes(k)});def(Object.prototype,'Delete',function(k){delete this[k]});def(Object.prototype,'Keys',function(){return Object.keys(this)});def(Number.prototype,'ToStr',function(){return String(this)});
function CreateObject(t,a){if(t=='roRegex'){const r=new RegExp(a,'g');return{MatchAll:s=>[...s.matchAll(r)].map(x=>[...x]),Match:s=>{const x=[...s.matchAll(r)][0];return x?[...x]:[]}}}
 let d;return{FromISO8601String(s){d=new Date(s)},AsSeconds(){return(d||new Date())/1000},GetWeekday(){return d.toLocaleDateString('en-US',{weekday:'long',timeZone:'UTC'})},GetMonth(){return d.getUTCMonth()+1},observeField(){}}}
const todayNum=()=>dayNumOf(TODAY),showToast=()=>{},showMenu=l=>{m.labels=l};
const m={reg:{Read:k=>reg[k]||'',Write:(k,v)=>{reg[k]=v},Flush(){}},view:0,marks:{},menu:{},menuTitle:{},menuActions:[],rowNodes:[1],rowTitles:[],open:{},ask:{},seen:{},asked:false};`;
const use = Object.keys(fn).filter(k => !hide.has(k));
const { m, f } = eval(pre + use.map(k => fn[k]).join('\n') + `;({m,f:{${use.join(',')}}})`);
m.data = feed; f.trackOpen();

// Browse: nothing on your Watch List shows up in a discovery row.
const rows = f.browseRows(), mine = new Set(rows[0].items.map(i => i.id));
A.equal(rows[0].title, 'Watch List');
for (const r of rows.slice(1)) for (const i of r.items) A(!mine.has(i.id), r.title + ' still has ' + i.t);
console.log(rows.map(r => r.title + ' ' + r.items.length).join(' | '), '| posters:', rows.reduce((a, r) => a + r.items.length, 0));
// Adding a show takes it out of its row, and the next one slides into its place.
const row = () => f.browseRows().find(r => r.title === 'Top on HBO Max').items, [x, y] = row().slice(3, 5);
m.marks[x.id] = { id: x.id, act: 'watch', at: 1 };
A(!row().some(i => i.id === x.id)); A.equal(row()[3].id, y.id); A(f.browseRows()[0].items.some(i => i.id === x.id));
// Episodes: what's out and unwatched stays on Tonight, one mark at a time.
const it = { id: 'paramount:test', t: 'Test', status: 'now', watching: true, noteT: '', statusT: '', eps: [[2007, '2026-12-11'], [2008, '2026-12-18']] };
feed.sections.push({ key: 'x', title: 'x', items: [it] });
m.seen[it.id] = { k: '', d: 0, e: 2006 }; m.view = 0;
A.equal(f.watchNote(it), '2 to watch: S2E7–S2E8');
f.markWatched(it.id, 'Test', 2007); A.equal(f.toWatch(it), 1);
it.status = 'wait'; A(f.viewSections()[0].items.includes(it));
f.markWatched(it.id, 'Test'); A(f.isSeen(it)); A(!f.viewSections()[0].items.includes(it));
if (process.argv[2]) A(f.viewSections()[0].items.some(i => i.id === process.argv[2]), process.argv[2] + ' is not on Tonight');
console.log('All checks passed');
