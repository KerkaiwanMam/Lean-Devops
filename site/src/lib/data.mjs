// อ่านลำดับบทและข้อมูลบทเรียน ใช้ร่วมกันทั้งตอน build, ตัวแปลงลิงก์ และตัวตรวจ
// npm สั่งจากโฟลเดอร์ site เสมอ จึงอ้างจาก cwd ได้ (import.meta.url ใช้ไม่ได้หลัง bundle)
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { parse } from 'yaml';

export const siteDir = process.cwd();
export const repoDir = resolve(siteDir, '..');
export const SITE = 'https://kerkaiwanmam.github.io';
export const BASE = '/Lean-Devops';
export const GITHUB = 'https://github.com/KerkaiwanMam/Lean-Devops';

const read = (name) => parse(readFileSync(resolve(siteDir, 'data', name), 'utf8'));

export const { stages, skills, chapters } = read('chapters.yaml');
export const moduleData = read('modules.yaml');
export const resources = read('resources.yaml');
export const labs = read('labs.yaml');
export const architecture = read('architecture.yaml');

// ผล CI ที่ scripts/fetch-status.mjs ดึงมาก่อน build ไม่มีก็ build ได้ หน้าสถานะจะบอกว่าไม่มีข้อมูล
const statusFile = resolve(siteDir, 'data', 'status.json');
export const status = existsSync(statusFile) ? JSON.parse(readFileSync(statusFile, 'utf8')) : null;

// สิ่งที่ต้องทำเป็นและเครื่องมือของแต่ละกลุ่มทักษะ อยู่ในตารางของ README.md ที่เดียว
const readme = readFileSync(resolve(repoDir, 'README.md'), 'utf8');
export const skillGroups = Object.entries(skills).map(([id, title]) => {
  const row = readme.match(new RegExp(`^\\| \\*\\*${title}\\*\\* \\| ([^|]+) \\| ([^|]+) \\|`, 'm'));
  if (!row) throw new Error(`README.md ไม่มีกลุ่มทักษะ ${title}`);
  return { id, title, can: row[1], tools: row[2] };
});

/** ตัดโค้ดจากไฟล์จริง ตั้งแต่บรรทัดที่มี from ถึงบรรทัดแรกหลังจากนั้นที่มี to */
export function excerpt({ file, from, to }) {
  const lines = readFileSync(resolve(repoDir, file), 'utf8').split('\n');
  const start = lines.findIndex((l) => l.includes(from));
  const end = lines.findIndex((l, i) => i >= start && l.includes(to));
  if (start < 0 || end < 0) throw new Error(`architecture.yaml: หา ${start < 0 ? from : to} ใน ${file} ไม่เจอ`);
  const part = lines.slice(start, end + 1);
  const indent = Math.min(...part.filter((l) => l.trim()).map((l) => l.search(/\S/)));
  return { code: part.map((l) => l.slice(indent)).join('\n'), start: start + 1, end: end + 1 };
}

// บทเรียนที่มีหัวข้อ "อ่านต่อ" ของตัวเอง แสดงรายการต่อท้ายหัวข้อนั้น และไม่แสดงลิงก์ที่มีอยู่แล้วซ้ำ
export function readingFor(id, markdown) {
  const own = markdown.split(/^## อ่านต่อ$/m)[1] ?? '';
  return { hasOwn: own !== '', items: moduleData[id].read.map((r) => resources[r]).filter((r) => !own.includes(`](${r.url})`)) };
}

// เอกสารนอก lessons/ ที่มีหน้าในเว็บ
export const docs = {
  'interview/round-1.md': 'interview-1',
  'interview/round-2.md': 'interview-2',
  'interview/round-3.md': 'interview-3',
  'interview/round-4.md': 'interview-4',
  'interview/round-5.md': 'interview-5',
  'interview/round-6.md': 'interview-6',
  'interview/round-7.md': 'interview-7',
  'GLOSSARY.md': 'glossary',
  'CAREER.md': 'career',
  'RESOURCES.md': 'resources',
};

export const lessonUrl = (id) => `${BASE}/lessons/${id}/`;
export const docUrl = (slug) => `${BASE}/docs/${slug}/`;
// บทที่มีบทเรียนเดียวไม่มีหน้าบทแยก ลิงก์ตรงไปที่บทเรียนเลย
export const chapterUrl = (chapter) =>
  chapter.modules.length === 1 ? lessonUrl(chapter.modules[0]) : `${BASE}/chapters/${chapter.id}/`;
