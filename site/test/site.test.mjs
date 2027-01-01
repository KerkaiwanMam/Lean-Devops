// เปิดเว็บที่ build แล้วใน Chromium: ทุกหน้าต้องแสดงครบ ไม่ล้นจอ และกดใช้งานได้
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { extname, join, resolve } from 'node:path';
import { chromium } from 'playwright';
import { BASE, chapters, moduleData, readingFor, repoDir, siteDir } from '../src/lib/data.mjs';

const dist = resolve(siteDir, 'dist');
const axe = readFileSync(createRequire(import.meta.url).resolve('axe-core/axe.min.js'), 'utf8');
const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.svg': 'image/svg+xml' };
const lessonCount = chapters.flatMap((c) => c.modules).length;

const server = createServer((req, res) => {
  const path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  try {
    if (!path.startsWith(`${BASE}/`)) throw new Error('นอก base');
    const file = join(dist, path.slice(BASE.length), path.endsWith('/') ? 'index.html' : '');
    res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' }).end(readFileSync(file));
  } catch {
    res.writeHead(404).end();
  }
});
await new Promise((ok) => server.listen(0, '127.0.0.1', ok));
const origin = `http://127.0.0.1:${server.address().port}`;
const browser = await chromium.launch();

async function everyPage() {
  const queue = readdirSync(dist, { recursive: true })
    .map((f) => f.replaceAll('\\', '/'))
    .filter((f) => f.endsWith('index.html'))
    .map((f) => `/${f.slice(0, -'index.html'.length)}`);
  const total = queue.length;
  const problems = [];
  let diagrams = 0;

  await Promise.all(Array.from({ length: 4 }, async () => {
    const page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
    let path;
    page.on('pageerror', (e) => problems.push(`${path} script: ${e.message}`));
    page.on('response', (r) => r.status() >= 400 && problems.push(`${path} ${r.status()} ${r.url()}`));
    while ((path = queue.shift())) {
      await page.goto(origin + BASE + path);
      const count = await page.locator('.diagram').count();
      diagrams += count;
      await page
        .waitForFunction((n) => document.querySelectorAll('.diagram[data-drawn] svg').length === n, count, { timeout: 15000 })
        .catch(() => problems.push(`${path} วาดแผนภาพไม่ครบ ${count} รูป`));
      const id = path.match(/^\/lessons\/(.+)\/$/)?.[1];
      const lesson = moduleData[id];
      if (lesson) {
        const plain = (s) => s.replace(/[`\s]+/g, '');
        if (plain(await page.textContent('.article-head .lead')) !== plain(lesson.why)) problems.push(`${path} เหตุผลไม่ตรงกับข้อมูล`);
        if (!plain(await page.textContent('.proof')).endsWith(plain(lesson.proof))) problems.push(`${path} ผลงานไม่ตรงกับข้อมูล`);
        const links = await page.locator('.reading li a').count();
        const { items } = readingFor(id, readFileSync(resolve(repoDir, 'lessons', `${id}.md`), 'utf8'));
        if (links !== items.length) problems.push(`${path} มีแหล่งเรียน ${links} จาก ${items.length} รายการ`);
        if ((await page.locator('h2:text-is("อ่านต่อ")').count()) !== 1) problems.push(`${path} ต้องมีหัวข้ออ่านต่ออันเดียว`);
      }
      for (const width of [1000, 390, 320]) {
        await page.setViewportSize({ width, height: 800 });
        const over = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth);
        if (over > 0) problems.push(`${path} ล้นจอ ${over}px ที่ความกว้าง ${width}px`);
      }
      await page.setViewportSize({ width: 1280, height: 900 });
      await page.evaluate(axe);
      for (const theme of ['night', 'day']) {
        const found = await page.evaluate(async (t) => {
          document.documentElement.dataset.theme = t;
          const r = await axe.run(document, { runOnly: ['wcag2a', 'wcag2aa'], resultTypes: ['violations'] });
          return r.violations.map((v) => `${v.id} ×${v.nodes.length} ${v.nodes[0].html.slice(0, 120)}`);
        }, theme);
        problems.push(...found.map((f) => `${path} [${theme}] ${f}`));
      }
    }
  }));
  assert.deepEqual(problems, []);
  return `${total} หน้า, แผนภาพ ${diagrams} รูป`;
}

async function journey() {
  const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await context.newPage();
  page.setDefaultTimeout(8000);
  const home = `${origin}${BASE}/`;
  const multi = chapters.find((c) => c.id === 'kubernetes');
  const [first, second, third] = multi.modules;

  // แผนที่ใช้ด้วยคีย์บอร์ดได้ และพาไปหน้าบท
  await page.goto(home);
  assert.equal(await page.textContent('#resume'), 'เริ่มบทเรียนแรก');
  await page.focus(`[data-node=${multi.id}]`);
  await page.keyboard.press('Enter');
  assert.match(await page.textContent('.panel-title'), new RegExp(multi.title));
  assert.ok(await page.locator('.panel-before .link').count());
  await page.click('.graph-panel .btn');
  await page.waitForURL(`**/chapters/${multi.id}/`);

  // ติ๊กเรียนจบจากหน้าบทและหน้าบทเรียน แล้วค่ายังอยู่
  await page.focus(`.parts input[data-mark="${first}"]`);
  await page.keyboard.press('Space');
  await page.goto(`${home}lessons/${second}/`);
  await page.check('.mark input');
  await page.reload();
  assert.ok(await page.isChecked('.mark input'));
  await page.goto(home);
  assert.match(await page.getAttribute('#resume', 'href'), new RegExp(`/lessons/${third}/$`));
  assert.equal(await page.textContent('.hero [data-count]'), `จบแล้ว 2 จาก ${lessonCount} บทเรียน`);

  // ธีมจำไว้ข้ามหน้า
  await page.click('.top-in > .prefs [data-theme-choice=day]');
  await page.reload();
  assert.equal(await page.evaluate(() => document.documentElement.dataset.theme), 'day');

  // ย้ายความคืบหน้าไปเครื่องใหม่
  const [download] = await Promise.all([page.waitForEvent('download'), page.click('#export')]);
  const phone = await (await browser.newContext({ viewport: { width: 390, height: 844 } })).newPage();
  await phone.goto(home);
  await phone.setInputFiles('#import', { name: 'bad.json', mimeType: 'application/json', buffer: Buffer.from('[1]') });
  await phone.getByText('ไฟล์นี้ไม่ใช่ความคืบหน้า').waitFor({ timeout: 8000 });
  await phone.setInputFiles('#import', await download.path());
  await phone.getByText('เพิ่ม 2 บทเรียน').waitFor({ timeout: 8000 });
  assert.equal(await phone.textContent('.hero [data-count]'), `จบแล้ว 2 จาก ${lessonCount} บทเรียน`);
  return 'แผนที่, ติ๊กเรียนจบ, เรียนต่อ, ธีม, ย้ายเครื่อง';
}

const results = await Promise.allSettled([everyPage(), journey()]);
await browser.close();
server.close();
for (const r of results) {
  if (r.status === 'fulfilled') console.log(`ผ่าน: ${r.value}`);
  else {
    console.error(r.reason);
    process.exitCode = 1;
  }
}
