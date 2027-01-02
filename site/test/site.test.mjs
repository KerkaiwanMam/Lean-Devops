// เปิดเว็บที่ build แล้วใน browser จริง: ทุกหน้าต้องแสดงครบ ไม่ล้นจอ และกดใช้งานได้
// เลือก browser ด้วย BROWSER=firefox หรือ webkit ค่าเริ่มต้นคือ chromium
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { extname, join, resolve } from 'node:path';
import playwright from 'playwright';
import { BASE, chapters, labs, moduleData, readingFor, repoDir, siteDir, skills, status } from '../src/lib/data.mjs';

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
const engine = process.env.BROWSER || 'chromium';
const browser = await playwright[engine].launch();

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
        for (const size of ['', 'xl']) {
          const over = await page.evaluate((s) => {
            document.documentElement.dataset.size = s;
            return document.documentElement.scrollWidth - innerWidth;
          }, size);
          if (over > 0) problems.push(`${path} ล้นจอ ${over}px ที่ความกว้าง ${width}px ${size && 'ตัวอักษรใหญ่สุด'}`);
        }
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

async function practice() {
  const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await context.newPage();
  page.setDefaultTimeout(8000);
  const home = `${origin}${BASE}/`;
  const index = JSON.parse(readFileSync(join(dist, 'search.json'), 'utf8'));
  const of = (k) => index.filter((e) => e.k === k).length;

  // ค้นหา: คำไทยต้องตรงกับจำนวนหน้าที่มีคำนั้นจริง ไม่ขาดไม่เกิน
  await page.goto(`${home}search/`);
  await page.fill('#q', 'เครื่องดับ');
  const real = index.filter((e) => e.t.includes('เครื่องดับ') || e.s.some(([h, , text]) => h.includes('เครื่องดับ') || text.includes('เครื่องดับ'))).length;
  assert.ok(real > 0);
  await page.getByText(`พบ ${real} รายการ`).waitFor();
  assert.equal(await page.locator('#results > li').count(), Math.min(real, 20));
  // ลิงก์ไปหัวข้อต้องมีหัวข้อนั้นจริง
  const ids = new Map();
  for (const e of index.filter((x) => x.u.startsWith(BASE))) {
    const path = e.u.split(/[?#]/)[0];
    if (!ids.has(path)) ids.set(path, new Set([...readFileSync(join(dist, path.slice(BASE.length), 'index.html'), 'utf8').matchAll(/ id="([^"]+)"/g)].map((m) => m[1].replace(/&#x26;|&amp;/g, '&').replace(/&#x27;|&#39;/g, "'"))));
    for (const slug of [e.u.split('#')[1], ...e.s.map(([, s]) => s)].filter(Boolean)) assert.ok(ids.get(path).has(slug), `ค้นหาลิงก์ไป ${path}#${slug} ที่ไม่มี`);
  }
  await page.fill('#q', 'rollback');
  await page.click('#kinds [data-kind=term]');
  assert.equal(await page.textContent('#results .item-title'), 'Rollback');
  await page.click('#results .item-title');
  await page.getByText('แสดง 1 คำ').waitFor();
  await page.goto(`${home}search/?q=zzzz`);
  await page.getByText('ไม่พบ “zzzz”').waitFor();

  // คลัง: กรองซ้อนกัน และค่าติดไปกับลิงก์
  await page.goto(`${home}library/`);
  await page.getByText(`แสดง ${of('resource')} รายการ`).waitFor();
  await page.selectOption('[name=kind]', 'paper');
  await page.selectOption('[name=chapter]', '8');
  const papers = await page.locator('#library > li:visible').count();
  assert.ok(papers > 0 && papers < of('resource'));
  await page.reload();
  assert.equal(await page.locator('#library > li:visible').count(), papers);

  // ซ้อมสัมภาษณ์: ต้องเปิดเฉลยก่อนให้คะแนน คะแนนจำไว้ และข้อที่คล่องแล้วถูกข้าม
  await page.goto(`${home}interview/`);
  assert.equal(await page.locator('.card.now').count(), 1);
  const first = await page.getAttribute('.card.now', 'id');
  assert.ok(await page.isDisabled('[data-score="2"]'));
  await page.click('.card.now summary');
  await page.click('[data-score="2"]');
  assert.notEqual(await page.getAttribute('.card.now', 'id'), first);
  await page.reload();
  await page.getByText(`ให้คะแนนแล้ว 1 จาก ${of('question')} ข้อ`).waitFor();
  await page.check('[name=weak]');
  await page.getByText(`ข้อ 1 จาก ${of('question') - 1}`).waitFor();
  const target = index.filter((e) => e.k === 'question').at(-1).u.split('#')[1];
  await page.goto(`${home}interview/#${target}`);
  await page.reload();
  assert.equal(await page.getAttribute('.card.now', 'id'), target);

  for (const name of ['glossary', 'interview']) {
    await page.goto(home + (name === 'glossary' ? 'docs/glossary/' : 'interview/'));
    const [file] = await Promise.all([page.waitForEvent('download'), page.click('.anki .btn')]);
    assert.equal(file.suggestedFilename(), `lean-devops-${name}.apkg`);
  }

  // คะแนนย้ายเครื่องไปพร้อมความคืบหน้า
  await page.goto(home);
  const [saved] = await Promise.all([page.waitForEvent('download'), page.click('#export')]);
  const other = await (await browser.newContext()).newPage();
  await other.goto(home);
  await other.setInputFiles('#import', await saved.path());
  await other.getByText('เพิ่ม คะแนนสัมภาษณ์ 1 ข้อ').waitFor({ timeout: 8000 });
  return 'ค้นหา, ศัพท์, คลัง, ซ้อมสัมภาษณ์, ดาวน์โหลด Anki, ย้ายคะแนน';
}

async function overview() {
  const page = await (await browser.newContext({ viewport: { width: 1280, height: 900 } })).newPage();
  page.setDefaultTimeout(8000);
  const home = `${origin}${BASE}/`;

  // ทักษะ: ติ๊กจบหนึ่งบทแล้ว ตัวเลขกับผลงานขึ้นตามข้อมูล
  await page.goto(`${home}skills/`);
  assert.equal(await page.locator('.proofs li:visible').count(), 0);
  assert.ok(await page.isVisible('#no-proof'));
  const id = chapters.flatMap((c) => c.modules).find((m) => moduleData[m].skills.length > 1);
  await page.goto(`${home}lessons/${id}/`);
  await page.check('.mark input');
  await page.goto(`${home}skills/`);
  assert.equal(await page.locator('.proofs li:visible').count(), 1);
  for (const s of Object.keys(skills)) {
    const of = Object.values(moduleData).filter((m) => m.skills.includes(s)).length;
    const row = page.locator(`.skill-sum li:has(a[href="#${s}"])`);
    assert.equal((await row.locator('[data-count]').textContent()).trim(), `จบแล้ว ${moduleData[id].skills.includes(s) ? 1 : 0} จาก ${of} บทเรียน`);
    assert.equal(await page.locator(`#${s} .skill-lessons li`).count(), of);
  }

  // สถานะ: ทุก lab มีแถว และไม่บอกว่าผ่านเมื่อไม่มีข้อมูลหรือมีงานที่ไม่ผ่าน
  await page.goto(`${home}status/`);
  for (const [lab, { ci = [] }] of Object.entries(labs)) {
    const jobs = ci.flatMap((c) => {
      const [name, job] = c.split('/');
      return (status?.runs[name]?.jobs ?? []).filter((j) => !job || j.name === job || j.name.startsWith(`${job} (`));
    });
    const want = !ci.length ? 'none' : !jobs.length ? 'unknown' : jobs.every((j) => j.ok) ? 'ok' : 'bad';
    assert.equal(await page.getAttribute(`[data-lab="${lab}"]`, 'data-result'), want, `สถานะของ ${lab}`);
  }
  return `ทักษะ, สถานะ ${status ? 'จากผล CI จริง' : 'แบบไม่มีข้อมูล'}`;
}

async function phone() {
  const size = { viewport: { width: 390, height: 844 }, hasTouch: true, ...(engine !== 'firefox' && { isMobile: true }) };
  const problems = [];
  const withDiagram = readdirSync(dist, { recursive: true })
    .map((f) => f.replaceAll('\\', '/'))
    .filter((f) => f.endsWith('index.html') && readFileSync(join(dist, f), 'utf8').includes('class="diagram"'));
  const queue = [...new Set([...withDiagram, 'index.html', 'interview/index.html', 'docs/glossary/index.html', 'library/index.html', 'skills/index.html'])];
  let smallest = Infinity;

  await Promise.all([1, 2].map(async () => {
    const context = await browser.newContext(size);
    // วัดการกระโดดของเนื้อหาระหว่างโหลด มีใน Chromium เท่านั้น
    await context.addInitScript(() => {
      window.shift = 0;
      if (PerformanceObserver.supportedEntryTypes.includes('layout-shift')) new PerformanceObserver((l) => l.getEntries().forEach((e) => { if (!e.hadRecentInput) window.shift += e.value; })).observe({ type: 'layout-shift', buffered: true });
    });
    const page = await context.newPage();
    for (let file; (file = queue.shift()); ) {
      const path = `/${file.slice(0, -'index.html'.length)}`;
      await page.goto(origin + BASE + path);
      await page.waitForFunction(() => !document.querySelector('.diagram:not([data-drawn])'), null, { timeout: 20000 }).catch(() => problems.push(`${path} วาดแผนภาพไม่ครบ`));
      const text = await page.$$eval('.diagram svg', (all) => all.map((s) => (16 * s.getBoundingClientRect().width) / s.viewBox.baseVal.width));
      smallest = Math.min(smallest, ...text);
      if (text.some((px) => px < 11)) problems.push(`${path} ตัวหนังสือในแผนภาพเล็ก ${Math.min(...text).toFixed(1)}px`);
      const shift = await page.evaluate(() => window.shift);
      if (shift > 0.1) problems.push(`${path} เนื้อหากระโดดตอนโหลด ${shift.toFixed(2)} เกิน 0.1`);
    }
  }));
  assert.deepEqual(problems, []);

  // ใช้ด้วยนิ้ว: เปิดเมนู ไปหน้าบท เปิดบทเรียน ติ๊กจบ
  const page = await (await browser.newContext(size)).newPage();
  page.setDefaultTimeout(8000);
  await page.goto(`${origin}${BASE}/`);
  await page.tap('#menu summary');
  await page.tap('.menu-panel a[href$="/chapters/docker/"]');
  await page.waitForURL('**/chapters/docker/');
  await page.tap('.parts a');
  await page.waitForURL('**/lessons/docker/1-run/');
  assert.equal(await page.getAttribute('.side-box', 'open'), null);
  await page.tap('.mark');
  assert.ok(await page.isChecked('.mark input'));
  return `มือถือ: ตัวหนังสือในแผนภาพเล็กสุด ${smallest.toFixed(1)}px${engine === 'chromium' ? ', เนื้อหาไม่กระโดด' : ''}, แตะใช้งานได้`;
}

async function weight() {
  // หน้าแรกต้องเบาพอสำหรับมือถือ นับขนาดจริงของทุกไฟล์ที่โหลด ก่อนบีบอัด
  const page = await (await browser.newContext()).newPage();
  const sizes = [];
  page.on('response', (r) => sizes.push(r.body().then((b) => b.length)));
  await page.goto(`${origin}${BASE}/`, { waitUntil: 'networkidle' });
  const kb = Math.round((await Promise.all(sizes)).reduce((a, b) => a + b, 0) / 1024);
  assert.ok(kb < 300, `หน้าแรกหนัก ${kb} KB เกิน 300 KB`);
  return `หน้าแรกโหลด ${sizes.length} ไฟล์ ${kb} KB ก่อนบีบอัด`;
}

console.log(`${engine} ${browser.version()}`);
const results = await Promise.allSettled([everyPage(), journey(), practice(), overview(), phone(), weight()]);
await browser.close();
server.close();
for (const r of results) {
  if (r.status === 'fulfilled') console.log(`ผ่าน: ${r.value}`);
  else {
    console.error(r.reason);
    process.exitCode = 1;
  }
}
