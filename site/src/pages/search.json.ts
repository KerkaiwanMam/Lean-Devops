// ดัชนีค้นหา: ข้อความทั้งเว็บแยกตามหัวข้อ หน้าค้นหาโหลดครั้งเดียวแล้วค้นในเครื่องผู้ใช้
import type { APIRoute } from 'astro';
import { getCollection, render } from 'astro:content';
import { getQuestions, getTerms, plain } from '../lib/cards';
import { getCourse } from '../lib/course';
import { BASE, docUrl, resources } from '../lib/data.mjs';
import { normalize, type Entry } from '../lib/search';

const clean = (md: string) =>
  normalize(
    md
      .replace(/^\s*(```|~~~).*$/gm, ' ')
      .replace(/!?\[([^\]]*)\]\([^)]*\)/g, '$1')
      .replace(/<\/?(details|summary|br|sub|sup|kbd|a|p|div)\b[^>]*>/g, ' ')
      .replace(/^\s*\|?[\s|:-]+\|\s*$/gm, ' ')
      .replace(/^(\s*[-*]) \[[ x]\]/gm, '$1')
      .replace(/\*\*|`|^\s*>\s?/gm, '')
      .replace(/(?<![\w*/])\*(?=\S)([^*\n]+?)(?<=\S)\*(?![\w*/])/g, '$1')
      .replace(/\s\|\s|^\||\|$/gm, ' ')
      .replace(/\s+/g, ' ')
      .trim(),
  );

/** แบ่งเนื้อหาตามหัวข้อ จับคู่กับ id ที่หน้าเว็บใช้จริง */
async function sections(entry: any): Promise<Entry['s']> {
  const { headings } = await render(entry);
  const slugs = headings.filter((h) => h.depth > 1);
  const out: [string, string, string[]][] = [['', '', []]];
  let fence = '';
  for (const line of entry.body.split('\n')) {
    const mark = line.match(/^\s*(`{3,}|~{3,})/)?.[1];
    if (mark && !fence) fence = mark;
    else if (mark && mark.startsWith(fence)) fence = '';
    if (!fence && /^# /.test(line)) continue;
    if (!fence && /^#{2,6} /.test(line)) {
      const h = slugs[out.length - 1];
      out.push([normalize(h?.text ?? ''), h?.slug ?? '', []]);
    } else out.at(-1)![2].push(line);
  }
  if (out.length - 1 !== slugs.length) throw new Error(`ดัชนีค้นหา: ${entry.id} นับหัวข้อได้ ${out.length - 1} แต่หน้าเว็บมี ${slugs.length}`);
  return out.map(([h, slug, lines]) => [h, slug, clean(lines.join('\n'))]);
}

export const GET: APIRoute = async () => {
  const { chapters, order } = await getCourse();
  const lessons = new Map((await getCollection('lessons')).map((e) => [e.id, e]));
  const docs = new Map((await getCollection('docs')).map((e) => [e.id, e]));
  const index: Entry[] = [];
  const add = (k: Entry['k'], t: string, u: string, s: Entry['s']) => index.push({ k, t: normalize(t), u, s });

  for (const c of chapters.filter((c) => c.overview)) add('lesson', `บท ${c.no} ${c.title}`, c.url, await sections(lessons.get(c.overview!)));
  for (const m of order) add('lesson', m.label, m.url, await sections(lessons.get(m.id)));
  for (const id of ['career', 'resources']) {
    add('doc', docs.get(id)!.body!.match(/^# (.+)$/m)![1], docUrl(id), await sections(docs.get(id)));
  }
  for (const t of await getTerms()) {
    const term = plain(t.term);
    add('term', term, `${docUrl('glossary')}?q=${encodeURIComponent(term)}`, [[t.group, '', normalize(plain(t.meaning) + (t.like ? ` เปรียบเหมือน: ${plain(t.like)}` : ''))]]);
  }
  for (const q of await getQuestions()) add('question', plain(q.question), `${BASE}/interview/#${q.id}`, [[`รอบ ${q.round}, ${q.group}`, '', normalize(plain(q.answer))]]);
  for (const r of Object.values<any>(resources)) add('resource', r.title, r.url, [[r.by, '', normalize(r.note)]]);
  return new Response(JSON.stringify(index), { headers: { 'content-type': 'application/json' } });
};
