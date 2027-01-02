// ตรวจลิงก์หลัง build: หน้าและหัวข้อปลายทางต้องมีจริง
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { BASE, GITHUB, repoDir, siteDir } from '../src/lib/data.mjs';

const dist = resolve(siteDir, 'dist');
const decode = (s) => s.replace(/&#x([0-9a-f]+);/gi, (_, h) => String.fromCodePoint(parseInt(h, 16)))
  .replace(/&#(\d+);/g, (_, d) => String.fromCodePoint(d)).replace(/&quot;/g, '"').replace(/&amp;/g, '&');
const pages = new Map();
for (const f of readdirSync(dist, { recursive: true }).filter((f) => f.endsWith('.html'))) {
  const html = readFileSync(join(dist, f), 'utf8');
  const url = `${BASE}/${f.replaceAll('\\', '/').replace(/index\.html$/, '')}`;
  pages.set(url, {
    ids: new Set([...html.matchAll(/ id="([^"]+)"/g)].map((m) => decode(m[1]))),
    hrefs: [...html.matchAll(/<a\b[^>]*? href="([^"]+)"/g)].map((m) => decode(m[1])),
  });
}

const errors = [];
let count = 0;
for (const [url, page] of pages) {
  for (const href of new Set(page.hrefs)) {
    const repoPath = href.match(new RegExp(`^${GITHUB}/(?:blob|tree)/HEAD/([^#]*)`));
    if (repoPath) {
      count++;
      if (!existsSync(resolve(repoDir, decodeURI(repoPath[1])))) errors.push(`${url}: ไม่มี ${repoPath[1]} ใน repo`);
      continue;
    }
    if (/^[a-z]+:/i.test(href)) continue;
    count++;
    const [path, hash] = href.replace(/\?[^#]*/, '').split('#');
    const target = path || url;
    const found = pages.get(target);
    if (!found) {
      if (!existsSync(join(dist, target.slice(BASE.length)))) errors.push(`${url}: ไม่มีหน้า ${href}`);
    } else if (hash && !found.ids.has(decodeURIComponent(hash))) errors.push(`${url}: ไม่มีหัวข้อ ${href}`);
  }
}
if (errors.length) {
  console.error(`ลิงก์เสีย ${errors.length} จุด\n${errors.join('\n')}`);
  process.exit(1);
}
console.log(`ลิงก์ภายในถูกต้อง ${count} จุด จาก ${pages.size} หน้า`);
