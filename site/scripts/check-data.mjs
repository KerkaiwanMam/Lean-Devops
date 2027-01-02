// ตรวจข้อมูลก่อน build: ทุกบทเรียนต้องมีที่อยู่ในแผนที่ และลำดับต้องไม่วนกัน
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { parse } from 'yaml';
import { architecture, chapters, excerpt, labs, moduleData, repoDir, resources, skills } from '../src/lib/data.mjs';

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
  if (!(m.hours > 0)) errors.push(`${id} ไม่มี hours`);
  for (const field of ['why', 'proof']) {
    if (typeof m[field] !== 'string' || !m[field].trim()) errors.push(`${id} ไม่มี ${field}`);
  }
  if (!m.skills?.length) errors.push(`${id} ไม่มี skills`);
  for (const s of m.skills ?? []) if (!skills[s]) errors.push(`${id} ใช้กลุ่มทักษะ ${s} ที่ไม่มีใน chapters.yaml`);
  const read = m.read ?? [];
  if (read.length < 2 || read.length > 5) errors.push(`${id} ต้องมี read 2–5 รายการ ตอนนี้มี ${read.length}`);
  if (new Set(read).size !== read.length) errors.push(`${id} มี read ซ้ำ`);
  for (const r of read) if (!resources[r]) errors.push(`${id} อ้าง ${r} ที่ไม่มีใน resources.yaml`);
}

const labDirs = readdirSync(resolve(repoDir, 'labs'), { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => d.name);
for (const d of labDirs) if (!labs[d]?.title || !labs[d]?.note) errors.push(`labs.yaml ต้องมี title และ note ของ labs/${d}`);
for (const id of Object.keys(labs)) if (!labDirs.includes(id)) errors.push(`labs.yaml มี ${id} แต่ไม่มีโฟลเดอร์ labs/${id}`);

const workflowDir = resolve(repoDir, '.github/workflows');
for (const [id, lab] of Object.entries(labs)) {
  for (const ci of lab.ci ?? []) {
    const [name, job] = ci.split('/');
    const file = resolve(workflowDir, `${name}.yml`);
    if (!existsSync(file)) errors.push(`labs.yaml: ${id} ใช้ workflow ${name} ที่ไม่มี`);
    // หน้าสถานะหา job จากชื่อที่แสดง ซึ่งตรงกับ id เมื่อ job ไม่ได้ตั้ง name
    else if (job && !(parse(readFileSync(file, 'utf8')).jobs[job] && !parse(readFileSync(file, 'utf8')).jobs[job].name)) errors.push(`labs.yaml: ${ci} ไม่มี job นี้ หรือ job ตั้ง name ไว้`);
  }
}
// เว็บต้องสร้างใหม่เมื่อ workflow ของ lab ตัวไหนเสร็จก็ตาม
const watched = parse(readFileSync(resolve(workflowDir, 'site.yml'), 'utf8')).on.workflow_run.workflows;
for (const name of new Set([...Object.values(labs).flatMap((l) => l.ci ?? []).map((c) => c.split('/')[0]), 'refs'])) {
  if (!watched.includes(name)) errors.push(`site.yml ต้องมี ${name} ใน workflow_run`);
}
for (const step of [...architecture.deploy, ...architecture.request]) {
  for (const l of step.lessons) if (!ids.includes(l)) errors.push(`architecture.yaml: ${step.id} อ้างบทเรียน ${l} ที่ไม่มี`);
  try { excerpt(step); } catch (e) { errors.push(e.message); }
}

const kinds = ['book', 'paper', 'docs', 'article', 'course'];
const levels = ['start', 'core', 'deep'];
const urls = new Map();
const used = new Set(Object.values(moduleData).flatMap((m) => m.read ?? []));
for (const [id, r] of Object.entries(resources)) {
  for (const field of ['title', 'by', 'note']) if (!r[field]) errors.push(`resources.yaml: ${id} ไม่มี ${field}`);
  if (!kinds.includes(r.kind)) errors.push(`resources.yaml: ${id} มี kind ที่ไม่รู้จัก: ${r.kind}`);
  if (!levels.includes(r.level)) errors.push(`resources.yaml: ${id} มี level ที่ไม่รู้จัก: ${r.level}`);
  if (!/^https:\/\//.test(r.url ?? '')) errors.push(`resources.yaml: ${id} ต้องมี url แบบ https`);
  if (urls.has(r.url)) errors.push(`resources.yaml: ${id} ลิงก์ซ้ำกับ ${urls.get(r.url)}`);
  urls.set(r.url, id);
  if (!used.has(id)) errors.push(`resources.yaml: ${id} ไม่มีบทเรียนไหนใช้`);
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
console.log(`ข้อมูลครบ: ${chapters.length} บท ${ids.length} บทเรียน แหล่งเรียน ${urls.size} รายการ`);
