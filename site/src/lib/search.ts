// ค้นแบบเทียบข้อความตรงตัว ภาษาไทยไม่เว้นวรรคระหว่างคำ การตัดคำจึงทำให้ได้ผลเกินมากกว่าช่วย
export type Kind = 'lesson' | 'term' | 'question' | 'resource' | 'doc';
/** k ชนิด, t ชื่อ, u ลิงก์, s หัวข้อ: [ชื่อหัวข้อ, id, ข้อความ] */
export interface Entry { k: Kind; t: string; u: string; s: [string, string, string][] }
export interface Hit { entry: Entry; score: number; sections: number[] }

// สระอำพิมพ์ได้สองแบบ หน้าตาเหมือนกันแต่เป็นคนละตัวอักษร
export const normalize = (s: string) => s.normalize('NFC').replace(/\u0e4d\u0e32/g, '\u0e33');
export const termsOf = (q: string) => [...new Set(normalize(q).toLowerCase().split(/\s+/).filter(Boolean))];

const latin = /[a-z0-9]/;
/** ตำแหน่งถัดไปที่เจอ คำอังกฤษต้องขึ้นต้นคำ เช่น pod ไม่ตรงกับ tripod */
export function find(text: string, term: string, from = 0): number {
  for (let at = text.indexOf(term, from); at >= 0; at = text.indexOf(term, at + 1)) {
    if (at === 0 || !latin.test(term[0]) || !latin.test(text[at - 1])) return at;
  }
  return -1;
}
const count = (text: string, term: string) => {
  let n = 0;
  for (let at = find(text, term); at >= 0 && n < 5; at = find(text, term, at + term.length)) n++;
  return n;
};

const lower = new WeakMap<Entry, { t: string; s: [string, string][] }>();
const lowered = (e: Entry) => {
  let v = lower.get(e);
  if (!v) lower.set(e, (v = { t: e.t.toLowerCase(), s: e.s.map(([h, , text]) => [h.toLowerCase(), text.toLowerCase()]) }));
  return v;
};

export function search(index: Entry[], query: string): Hit[] {
  const terms = termsOf(query);
  if (!terms.length) return [];
  const phrase = terms.join(' ');
  const hits: Hit[] = [];
  for (const entry of index) {
    const { t, s } = lowered(entry);
    const inTitle = terms.filter((w) => find(t, w) >= 0);
    const found = new Set(inTitle);
    const scored: [number, number][] = [];
    s.forEach(([h, text], i) => {
      let score = 0;
      let matched = 0;
      for (const w of terms) {
        const head = find(h, w) >= 0;
        const n = count(text, w);
        if (!head && !n) continue;
        matched++;
        found.add(w);
        score += (head ? 6 : 0) + n * 0.5;
      }
      if (!matched) return;
      if (matched === terms.length) score += 4;
      if (terms.length > 1 && (h.includes(phrase) || text.includes(phrase))) score += 4;
      scored.push([i, score]);
    });
    if (found.size < terms.length) continue;
    scored.sort((a, b) => b[1] - a[1]);
    const exact = t === phrase || t.startsWith(`${phrase} (`);
    const score = inTitle.length * 10 + (exact ? 30 : 0) + (scored[0]?.[1] ?? 0) + scored.slice(1).reduce((n, [, x]) => n + Math.min(x, 3) * 0.2, 0);
    hits.push({ entry, score, sections: scored.map(([i]) => i) });
  }
  return hits.sort((a, b) => b.score - a.score);
}

/** ตัดข้อความรอบคำแรกที่เจอ คืนเป็นชิ้น [ข้อความ, เน้นไหม] */
export function excerpt(text: string, query: string, before = 50, length = 170): [string, boolean][] {
  const terms = termsOf(query);
  const low = text.toLowerCase();
  const first = Math.min(...terms.map((w) => find(low, w)).filter((x) => x >= 0), Infinity);
  let start = first === Infinity ? 0 : Math.max(0, first - before);
  if (start) {
    // เริ่มที่ช่องว่างถ้ามี และไม่ตัดกลางสระหรือวรรณยุกต์
    const space = text.indexOf(' ', start);
    if (space >= 0 && space < first) start = space + 1;
    else while (start < first && /[\p{M}\u0e30\u0e32\u0e33\u0e45]/u.test(text[start])) start++;
  }
  let end = Math.min(text.length, start + length);
  while (end < text.length && /[\p{M}\u0e30\u0e32\u0e33\u0e45]/u.test(text[end])) end++;
  return [...(start ? [['… ', false] as [string, boolean]] : []), ...marks(text.slice(start, end), query), ...(end < text.length ? [[' …', false] as [string, boolean]] : [])];
}
export function marks(text: string, query: string): [string, boolean][] {
  const terms = termsOf(query);
  const low = text.toLowerCase();
  const out: [string, boolean][] = [];
  let at = 0;
  while (at < text.length) {
    let next = Infinity;
    let size = 0;
    for (const w of terms) {
      const i = find(low, w, at);
      if (i >= 0 && (i < next || (i === next && w.length > size))) { next = i; size = w.length; }
    }
    if (next === Infinity) break;
    if (next > at) out.push([text.slice(at, next), false]);
    out.push([text.slice(next, next + size), true]);
    at = next + size;
  }
  if (at < text.length) out.push([text.slice(at), false]);
  return out;
}
