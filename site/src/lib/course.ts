import { getCollection } from 'astro:content';
import { chapters as rawChapters, chapterUrl, lessonUrl, moduleData, readingFor, skills, stages } from './data.mjs';

export interface Resource {
  title: string;
  by: string;
  year?: number;
  kind: 'book' | 'paper' | 'docs' | 'article' | 'course';
  level: 'start' | 'core' | 'deep';
  free?: boolean;
  url: string;
  note: string;
}
export interface Module {
  id: string;
  code: string;
  title: string;
  /** ชื่อพร้อมเลข สำหรับใช้นอกบทของตัวเอง */
  label: string;
  goal: string;
  requires: string[];
  hours: number;
  skills: string[];
  why: string;
  proof: string;
  reading: { hasOwn: boolean; items: Resource[] };
  url: string;
  chapter: Chapter;
  /** บทเรียนบอกสิ่งที่ต้องรู้ก่อนไว้ในเนื้อหาแล้ว */
  statesPrereqs: boolean;
  statesHours: boolean;
}
export interface Chapter {
  no: number;
  id: string;
  title: string;
  stage: string;
  overview?: string;
  goal: string;
  url: string;
  modules: Module[];
  /** บทที่ต้องจบก่อน รวมจาก requires ของทุกบทเรียนในบท */
  requires: number[];
}

const plain = (md: string) => md.replace(/\[([^\]]+)\]\([^)]*\)/g, '$1').replace(/[*`]/g, '').trim();
const heading = (body: string) => plain(body.match(/^# (.+)$/m)![1]);
const goalOf = (body: string) => plain(body.match(/\*\*(?:จบตอนนี้ทำได้|เป้าหมาย):\*\*(.+)/)?.[1] ?? '');

async function load() {
  const bodies = new Map((await getCollection('lessons')).map((e) => [e.id, e.body ?? '']));
  const body = (id: string) => {
    const text = bodies.get(id);
    if (text === undefined) throw new Error(`ไม่พบบทเรียน ${id}`);
    return text;
  };
  const modules = new Map<string, Module>();

  const chapters: Chapter[] = rawChapters.map((raw: any) => {
    const single = raw.modules.length === 1;
    const chapter: Chapter = {
      ...raw,
      url: chapterUrl(raw),
      goal: goalOf(body(raw.overview ?? raw.modules.at(-1))),
      modules: [],
      requires: [],
    };
    chapter.modules = raw.modules.map((id: string) => {
      const text = body(id);
      const [, code, rest] = heading(text).match(/^(?:บทที่ )?(\d+(?:\.\d+)?)?:? ?(.+)$/)!;
      const title = single ? raw.title : rest;
      const m: Module = {
        id,
        code: code ?? 'เริ่ม',
        title,
        label: !code ? title : code.includes('.') ? `${code} ${title}` : `บท ${code} ${title}`,
        goal: goalOf(text),
        requires: moduleData[id].requires,
        hours: moduleData[id].hours,
        skills: moduleData[id].skills.map((s: string) => skills[s]),
        why: moduleData[id].why,
        proof: moduleData[id].proof,
        reading: readingFor(id, text),
        url: lessonUrl(id),
        chapter,
        statesPrereqs: text.includes('**ต้องรู้ก่อน:**'),
        statesHours: /\*\*เวลา/.test(text),
      };
      modules.set(id, m);
      return m;
    });
    return chapter;
  });

  for (const c of chapters) {
    const from = new Set(c.modules.flatMap((m) => m.requires.map((r) => modules.get(r)!.chapter.no)));
    from.delete(c.no);
    c.requires = [...from].sort((a, b) => a - b);
  }
  return { stages, chapters, modules, order: [...modules.values()] };
}

let cached: ReturnType<typeof load> | undefined;
export const getCourse = () => (import.meta.env.DEV ? load() : (cached ??= load()));
