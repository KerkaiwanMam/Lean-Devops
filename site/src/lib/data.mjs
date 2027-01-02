// อ่านลำดับบทและข้อมูลบทเรียน ใช้ร่วมกันทั้งตอน build, ตัวแปลงลิงก์ และตัวตรวจ
// npm สั่งจากโฟลเดอร์ site เสมอ จึงอ้างจาก cwd ได้ (import.meta.url ใช้ไม่ได้หลัง bundle)
import { readFileSync } from 'node:fs';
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
