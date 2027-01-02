// แยกศัพท์และคำถามสัมภาษณ์ออกจากหน้าที่แปลงแล้ว ใช้ร่วมกันในหน้าซ้อม, ค้นหา และไฟล์ Anki
import { createHash } from 'node:crypto';
import { getCollection } from 'astro:content';

export interface Term { id: string; group: string; term: string; meaning: string; like: string }
export interface Question { id: string; round: number; roundTitle: string; group: string; question: string; answer: string }

const entities: Record<string, string> = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' };
export const plain = (html: string) =>
  html
    .replace(/<\/(p|li|pre|td|tr)>|<br\s*\/?>/g, ' ')
    .replace(/<[^>]+>/g, '')
    .replace(/&#x([0-9a-f]+);/gi, (_, h) => String.fromCodePoint(parseInt(h, 16)))
    .replace(/&#(\d+);/g, (_, d) => String.fromCodePoint(Number(d)))
    .replace(/&(\w+);/g, (m, e) => entities[e] ?? m)
    .replace(/\s+/g, ' ')
    .trim();
// id มาจากข้อความ สลับลำดับหรือแทรกข้อใหม่แล้วคะแนนเดิมยังตรงข้อ
const idOf = (prefix: string, text: string) => `${prefix}-${createHash('sha1').update(text).digest('hex').slice(0, 10)}`;

async function html(id: string) {
  const entry = (await getCollection('docs')).find((e) => e.id === id);
  if (!entry?.rendered?.html) throw new Error(`ไม่มีเนื้อหาของ ${id}`);
  return { html: entry.rendered.html, body: entry.body ?? '' };
}
const unique = <T extends { id: string }>(list: T[]) => {
  const seen = new Set<string>();
  for (const { id } of list) {
    if (seen.has(id)) throw new Error(`การ์ดซ้ำกัน: ${id}`);
    seen.add(id);
  }
  return list;
};

export async function getTerms(): Promise<Term[]> {
  const doc = await html('glossary');
  const terms: Term[] = [];
  let group = '';
  for (const [, h2, row] of doc.html.matchAll(/<h2[^>]*>([\s\S]*?)<\/h2>|<tr>([\s\S]*?)<\/tr>/g)) {
    if (h2) group = plain(h2);
    const cells = [...(row ?? '').matchAll(/<td[^>]*>([\s\S]*?)<\/td>/g)].map((m) => m[1].trim());
    if (!cells.length) continue;
    const [term, meaning, like = ''] = cells;
    terms.push({ id: idOf('t', `${group}|${plain(term)}`), group, term, meaning, like: plain(like) === '–' ? '' : like });
  }
  const expected = doc.body.match(/^\| \*\*/gm)?.length;
  if (terms.length !== expected) throw new Error(`อ่านศัพท์ได้ ${terms.length} จาก ${expected} คำ`);
  return unique(terms);
}

export async function getQuestions(): Promise<Question[]> {
  const rounds = (await getCollection('docs')).filter((e) => e.id.startsWith('interview-')).sort((a, b) => a.id.localeCompare(b.id));
  const out: Question[] = [];
  for (const entry of rounds) {
    const doc = await html(entry.id);
    const round = Number(entry.id.split('-')[1]);
    const roundTitle = doc.body.match(/^# .*?รอบ \d+: (.+)$/m)![1];
    const before = out.length;
    let group = '';
    let front = '';
    // ทุกอย่างระหว่างหัวข้อ (หรือข้อก่อนหน้า) กับ <details> คือคำถาม
    for (const part of doc.html.split(/(<h2[^>]*>[\s\S]*?<\/h2>|<details>[\s\S]*?<\/details>)/)) {
      if (part.startsWith('<h2')) { group = plain(part); front = ''; }
      else if (part.startsWith('<details>')) {
        const question = front.trim().replace(/^<p><strong>\d+\. ([\s\S]*?)<\/strong><\/p>$/, '<p>$1</p>');
        const answer = part.replace(/^<details>\s*<summary>[\s\S]*?<\/summary>/, '').replace(/<\/details>$/, '').trim();
        if (!group || !question || !answer) throw new Error(`อ่านคำถามไม่ได้ใน ${entry.id} หัวข้อ ${group}`);
        out.push({ id: idOf('q', plain(question)), round, roundTitle, group, question, answer });
        front = '';
      } else front = part;
    }
    const expected = doc.body.match(/<details>/g)?.length;
    if (out.length - before !== expected) throw new Error(`${entry.id}: อ่านได้ ${out.length - before} จาก ${expected} ข้อ`);
  }
  return unique(out);
}
