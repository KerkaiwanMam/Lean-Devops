// เปิดทุกลิงก์ใน resources.yaml แล้วเทียบว่าเป็นเรื่องที่อ้างจริง ส่วนลิงก์อื่นใน RESOURCES.md ตรวจแค่ว่าเปิดได้
//   เสีย      เปิดไม่ได้ (404, 410, ไม่มีโดเมน) หรือหน้าไม่มีชื่อเรื่อง → จบด้วย exit 1
//   ดูเอง     เว็บไม่ให้โปรแกรมเปิด (403, 429) หรือช้าเกินไป บอกไม่ได้ว่าเสีย
import { appendFileSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import { repoDir, resources } from '../src/lib/data.mjs';

const known = new Set(Object.values(resources).map((r) => r.url));
const others = [...new Set(readFileSync(resolve(repoDir, 'RESOURCES.md'), 'utf8').match(/(?<=\]\()https?:[^)\s]+/g))].filter((url) => !known.has(url));
const all = [...Object.entries(resources), ...others.map((url) => ['RESOURCES.md', { url }])];

const headers = {
  'user-agent': 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Safari/537.36',
  accept: 'text/html,application/pdf;q=0.9,*/*;q=0.8',
  'accept-language': 'en',
};
const entities = { amp: '&', quot: '"', apos: "'", '#39': "'", '#x27': "'", rsquo: "'", '#8217': "'" };
const fold = (s) =>
  s.replace(/&([#\w]+);/g, (m, e) => entities[e.toLowerCase()] ?? ' ').normalize('NFKD').replace(/\p{M}/gu, '').toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ');
const words = (title) => [...new Set(fold(title).split(' ').filter((w) => w.length > 2 && !/^(the|and|for|with|edition|\d(st|nd|rd|th))$/.test(w)))];

async function check([id, r]) {
  for (let attempt = 1; ; attempt++) {
    try {
      const res = await fetch(r.url, { headers, signal: AbortSignal.timeout(30_000) });
      if (res.status === 404 || res.status === 410) return { id, r, state: 'เสีย', why: `HTTP ${res.status}` };
      if (!res.ok) {
        // ปฏิเสธโปรแกรมตรง ๆ ลองซ้ำก็ได้คำตอบเดิม
        if (attempt < 3 && (res.status === 429 || res.status >= 500)) { await sleep(3000 * attempt); continue; }
        return { id, r, state: 'ดูเอง', why: `HTTP ${res.status}` };
      }
      if (/pdf/.test(res.headers.get('content-type') ?? '')) {
        const head = Buffer.from(await res.arrayBuffer()).subarray(0, 5).toString();
        return head === '%PDF-' ? { id, r, state: 'เปิดได้', why: 'PDF เปิดได้ ไม่ได้เทียบชื่อเรื่อง' } : { id, r, state: 'เสีย', why: 'ไม่ใช่ไฟล์ PDF' };
      }
      if (!r.title) return { id, r, state: 'เปิดได้', why: '' };
      const html = await res.text();
      // หน้ากันโปรแกรมที่ตอบ 200 เช่น Cloudflare
      if (/<title[^>]*>\s*(one moment|just a moment|attention required|checking your browser|access denied)/i.test(html)) {
        return { id, r, state: 'ดูเอง', why: 'เว็บขึ้นหน้ากันโปรแกรม' };
      }
      const page = new Set(fold(html).split(' '));
      const want = words(r.title);
      const missing = want.filter((w) => !page.has(w));
      const title = html.match(/<title[^>]*>([^<]*)/i)?.[1].trim().replace(/\s+/g, ' ').slice(0, 90) ?? '';
      if (missing.length > want.length * 0.34) return { id, r, state: 'เสีย', why: `ชื่อเรื่องไม่ตรง ขาด ${missing.join(' ')} | หน้าเขียนว่า: ${title}` };
      // ชื่อคนแรกกับปี ใช้ช่วยดู ไม่นับว่าเสีย
      const surname = fold(r.by.split(',')[0].replace(/และคณะ/, '')).trim().split(' ').at(-1);
      const notes = [];
      if (['book', 'paper'].includes(r.kind)) {
        if (surname && !page.has(surname)) notes.push(`ไม่พบชื่อ ${surname}`);
        if (r.year && !page.has(String(r.year))) notes.push(`ไม่พบปี ${r.year}`);
      }
      return { id, r, state: 'เปิดได้', why: [title, ...notes].join(' | ') };
    } catch (e) {
      const code = e.cause?.code ?? e.name;
      if (attempt < 3) { await sleep(3000 * attempt); continue; }
      return { id, r, state: code === 'ENOTFOUND' ? 'เสีย' : 'ดูเอง', why: code };
    }
  }
}

// เปิดทีละ 16 หน้า แต่เว็บเดียวกันทีละหน้า จะได้ไม่ถูกมองว่ารบกวน
const byHost = Map.groupBy(all, ([, r]) => new URL(r.url).host);
const queue = [...byHost.values()].sort((a, b) => b.length - a.length);
const results = [];
await Promise.all(Array.from({ length: 16 }, async () => {
  for (let group; (group = queue.shift()); ) for (const entry of group) results.push(await check(entry));
}));

const states = ['เสีย', 'ดูเอง', 'เปิดได้'];
results.sort((a, b) => states.indexOf(a.state) - states.indexOf(b.state) || a.id.localeCompare(b.id));
for (const { id, r, state, why } of results) console.log(`${state}\t${id}\t${why}\t${r.url}`);
const count = (s) => results.filter((x) => x.state === s).length;
const summary = `ตรวจ ${results.length} ลิงก์: ${states.map((s) => `${s} ${count(s)}`).join(', ')}`;
console.log(`\n${summary}`);
// หน้าสถานะของเว็บอ่านไฟล์นี้จาก artifact ของ workflow refs
writeFileSync('refs.json', JSON.stringify({ total: results.length, items: results.filter((x) => x.state !== 'เปิดได้').map(({ id, r, state, why }) => ({ id, url: r.url, title: r.title, broken: state === 'เสีย', why })) }));
if (process.env.GITHUB_STEP_SUMMARY) {
  const rows = results.filter((x) => x.state !== 'เปิดได้').map((x) => `| ${x.state} | [${x.id}](${x.r.url}) | ${x.why.replaceAll('|', '/')} |`);
  appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${summary}\n\n${rows.length ? `| ผล | แหล่ง | เหตุผล |\n|---|---|---|\n${rows.join('\n')}\n` : ''}`);
}
process.exit(count('เสีย') ? 1 : 0);
