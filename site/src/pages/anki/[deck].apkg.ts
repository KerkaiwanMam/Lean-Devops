import type { APIRoute } from 'astro';
import { buildApkg } from '../../lib/apkg.mjs';
import { getQuestions, getTerms } from '../../lib/cards';
import { SITE } from '../../lib/data.mjs';

// ลิงก์ในการ์ดเปิดจากนอกเว็บ ต้องเป็นที่อยู่เต็ม
const full = (html: string) => html.replace(/href="\//g, `href="${SITE}/`);
const tag = (s: string) => s.replace(/\s+/g, '-');
const head = '<p class="group">{{หมวด}}</p>';

const decks = {
  'lean-devops-glossary': async () => ({
    type: 'Lean DevOps ศัพท์',
    fields: ['คำ', 'ความหมาย', 'เปรียบเหมือน', 'หมวด'],
    front: `${head}<p class="front">{{คำ}}</p>`,
    back: '{{FrontSide}}<hr id="answer"><p>{{ความหมาย}}</p>{{#เปรียบเหมือน}}<p>เปรียบเหมือน: {{เปรียบเหมือน}}</p>{{/เปรียบเหมือน}}',
    notes: (await getTerms()).map((t) => ({
      id: t.id, deck: `Lean DevOps::ศัพท์::${t.group}`, tags: ['ศัพท์', tag(t.group)], values: [t.term, t.meaning, t.like, t.group].map(full),
    })),
  }),
  'lean-devops-interview': async () => ({
    type: 'Lean DevOps สัมภาษณ์',
    fields: ['คำถาม', 'โครงคำตอบ', 'หมวด'],
    front: `${head}<div class="front">{{คำถาม}}</div>`,
    back: '{{FrontSide}}<hr id="answer">{{โครงคำตอบ}}',
    notes: (await getQuestions()).map((q) => ({
      id: q.id, deck: `Lean DevOps::สัมภาษณ์::รอบ ${q.round} ${q.roundTitle}`, tags: ['สัมภาษณ์', `รอบ-${q.round}`],
      values: [q.question, q.answer, `รอบ ${q.round}, ${q.group}`].map(full),
    })),
  }),
};

export const getStaticPaths = () => Object.keys(decks).map((deck) => ({ params: { deck } }));
export const GET: APIRoute = async ({ params }) =>
  new Response(new Uint8Array(buildApkg(await decks[params.deck as keyof typeof decks]())), { headers: { 'content-type': 'application/octet-stream' } });
