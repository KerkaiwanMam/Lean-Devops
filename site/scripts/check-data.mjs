// ตรวจข้อมูลก่อน build: ทุกบทเรียนต้องมีที่อยู่ในแผนที่ และลำดับต้องไม่วนกัน
import { readdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { chapters, moduleData, repoDir } from '../src/lib/data.mjs';

const errors = [];
const files = readdirSync(resolve(repoDir, 'lessons'), { recursive: true })
  .filter((f) => f.endsWith('.md'))
  .map((f) => f.slice(0, -3).replaceAll('\\', '/'));
const placed = chapters.flatMap((c) => [...c.modules, ...(c.overview ? [c.overview] : [])]);
const ids = chapters.flatMap((c) => c.modules);

for (const f of files) if (!placed.includes(f)) errors.push(`lessons/${f}.md ยังไม่อยู่ใน chapters.yaml`);
for (const p of placed) if (!files.includes(p)) errors.push(`chapters.yaml อ้าง ${p} แต่ไม่มีไฟล์`);
for (const p of placed) if (placed.indexOf(p) !== placed.lastIndexOf(p)) errors.push(`${p} อยู่ใน chapters.yaml ซ้ำ`);
for (const id of ids) if (!moduleData[id]) errors.push(`${id} ไม่มีใน modules.yaml`);
for (const [id, m] of Object.entries(moduleData)) {
  if (!ids.includes(id)) errors.push(`modules.yaml มี ${id} แต่ไม่อยู่ในบทใด`);
  if (!Array.isArray(m.requires)) errors.push(`${id} ไม่มี requires`);
  for (const r of m.requires ?? []) {
    if (!ids.includes(r)) errors.push(`${id} ต้องรู้ ${r} ก่อน แต่ไม่มีบทเรียนนี้`);
  }
}

if (!errors.length) {
  const state = new Map();
  const walk = (id, path) => {
    if (state.get(id) === 'done') return;
    if (state.get(id) === 'open') return void errors.push(`ลำดับวนกัน: ${[...path, id].join(' → ')}`);
    state.set(id, 'open');
    for (const r of moduleData[id].requires) walk(r, [...path, id]);
    state.set(id, 'done');
  };
  ids.forEach((id) => walk(id, []));
}

if (errors.length) {
  console.error(errors.join('\n'));
  process.exit(1);
}
console.log(`ข้อมูลครบ: ${chapters.length} บท ${ids.length} บทเรียน`);
