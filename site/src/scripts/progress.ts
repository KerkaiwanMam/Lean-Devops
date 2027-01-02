// ความคืบหน้าเก็บใน browser ของผู้เรียนเท่านั้น ไม่ส่งไปไหน
const KEY = 'lean-devops-progress-v1';
export interface Progress { done: Record<string, string>; last?: { id: string; url: string; label: string };
  /** คะแนนซ้อมสัมภาษณ์ 0–3 ตาม id ของคำถาม */
  scores?: Record<string, number> }

let memory: Progress = { done: {} };

export function read(): Progress {
  try {
    const raw = localStorage.getItem(KEY);
    if (raw) {
      const p = JSON.parse(raw);
      if (p && typeof p.done === 'object' && p.done) return p;
    }
  } catch {}
  return memory;
}

export function write(p: Progress) {
  memory = p;
  try { localStorage.setItem(KEY, JSON.stringify(p)); } catch {}
  paint();
}

export function setDone(id: string, done: boolean) {
  const p = read();
  if (done) p.done[id] = new Date().toISOString();
  else delete p.done[id];
  write(p);
}

const ids = (v: string | undefined) => (v ?? '').split(' ').filter(Boolean);
const all = <T extends HTMLElement>(sel: string) => document.querySelectorAll<T>(sel);

export function paint() {
  const { done } = read();
  const count = (list: string[]) => list.filter((id) => done[id]).length;

  all<HTMLInputElement>('input[data-mark]').forEach((el) => { el.checked = !!done[el.dataset.mark!]; });
  // สถานะของกลุ่มบทเรียน: none, some, all
  all('[data-track]').forEach((el) => {
    const list = ids(el.dataset.track);
    const n = count(list);
    el.dataset.state = n === 0 ? 'none' : n === list.length ? 'all' : 'some';
    el.style.setProperty('--done-share', String(n / list.length));
  });
  all('[data-count]').forEach((el) => {
    const list = ids(el.dataset.count);
    el.textContent = `จบแล้ว ${count(list)} จาก ${list.length} บทเรียน`;
  });
  // ข้อความสำหรับโปรแกรมอ่านหน้าจอ เพราะสถานะปกติบอกด้วยสี
  all('[data-done-label]').forEach((el) => { el.textContent = done[el.dataset.doneLabel!] ? ' (จบแล้ว)' : ''; });
  document.dispatchEvent(new Event('progresschange'));
}

document.addEventListener('change', (e) => {
  const el = e.target as HTMLInputElement;
  if (el.matches?.('input[data-mark]')) setDone(el.dataset.mark!, el.checked);
});
window.addEventListener('storage', (e) => { if (e.key === KEY) paint(); });
window.addEventListener('pageshow', (e) => { if (e.persisted) paint(); });

paint();
