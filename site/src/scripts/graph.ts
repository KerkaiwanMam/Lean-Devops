import { read } from './progress';

interface N { id: string; code: string; title: string; goal: string; url: string }
const NS = 'http://www.w3.org/2000/svg';

function h(tag: string, cls = '', ...kids: (Node | string)[]) {
  const el = document.createElement(tag);
  if (cls) el.className = cls;
  el.append(...kids);
  return el;
}

document.querySelectorAll<HTMLElement>('[data-graph]').forEach((root) => {
  const { nodes, edges, openLabel } = JSON.parse(root.querySelector('script')!.textContent!) as {
    nodes: N[]; edges: [string, string][]; openLabel: string;
  };
  const field = root.querySelector<HTMLElement>('.graph-field')!;
  const svg = root.querySelector<SVGSVGElement>('.graph-lines')!;
  const panel = root.querySelector<HTMLElement>('.graph-panel')!;
  const byId = new Map(nodes.map((n) => [n.id, n]));
  const buttons = new Map([...root.querySelectorAll<HTMLButtonElement>('[data-node]')].map((b) => [b.dataset.node!, b]));
  let selected = '';

  const paths = edges.map(([from, to]) => {
    const p = document.createElementNS(NS, 'path');
    svg.append(p);
    return { from, to, p };
  });

  function draw() {
    const box = field.getBoundingClientRect();
    if (!box.width) return;
    svg.setAttribute('viewBox', `0 0 ${box.width} ${box.height}`);
    const stacked = getComputedStyle(field).gridTemplateColumns.split(' ').length === 1;
    for (const { from, to, p } of paths) {
      const a = buttons.get(from)!.getBoundingClientRect();
      const b = buttons.get(to)!.getBoundingClientRect();
      const rel = (r: DOMRect) => ({ l: r.left - box.left, r: r.right - box.left, t: r.top - box.top, b: r.bottom - box.top, x: r.left - box.left + r.width / 2, y: r.top - box.top + r.height / 2 });
      const s = rel(a), e = rel(b);
      let d: string;
      if (e.l > s.r && !(stacked && e.t >= s.b)) {
        const m = (e.l - s.r) / 2;
        d = `M${s.r} ${s.y}C${s.r + m} ${s.y} ${e.l - m} ${e.y} ${e.l} ${e.y}`;
      } else if (Math.abs(s.x - e.x) < 8 && e.t - s.b > a.height) {
        // ข้ามกล่องที่คั่นอยู่ในแนวเดียวกัน
        const out = Math.max(s.r, e.r) + 26;
        d = `M${s.r} ${s.y}C${out} ${s.y} ${out} ${e.y} ${e.r} ${e.y}`;
      } else {
        const m = Math.max(14, (e.t - s.b) / 2);
        d = `M${s.x} ${s.b}C${s.x} ${s.b + m} ${e.x} ${e.t - m} ${e.x} ${e.t}`;
      }
      p.setAttribute('d', d);
    }
  }

  function links(title: string, cls: string, list: N[]) {
    const wrap = h('div', cls, h('p', 'panel-label', title));
    const ul = h('ul');
    for (const n of list) {
      const b = h('button', 'link', `${n.code} ${n.title}`) as HTMLButtonElement;
      b.type = 'button';
      b.addEventListener('click', () => { select(n.id); buttons.get(n.id)!.focus({ preventScroll: true }); });
      ul.append(h('li', '', b));
    }
    wrap.append(ul);
    return wrap;
  }

  function select(id: string) {
    selected = id;
    const before = new Set(edges.filter(([, t]) => t === id).map(([f]) => f));
    const after = new Set(edges.filter(([f]) => f === id).map(([, t]) => t));
    root.classList.add('focused');
    buttons.forEach((b, k) => {
      b.setAttribute('aria-pressed', String(k === id));
      b.dataset.rel = k === id ? 'self' : before.has(k) ? 'before' : after.has(k) ? 'after' : 'none';
    });
    paths.forEach(({ from, to, p }) => {
      const rel = to === id ? 'before' : from === id ? 'after' : 'none';
      p.dataset.rel = rel;
      if (rel !== 'none') svg.append(p);
    });
    const n = byId.get(id)!;
    const open = h('a', 'btn', openLabel) as HTMLAnchorElement;
    open.href = n.url;
    const pick = (s: Set<string>) => nodes.filter((x) => s.has(x.id));
    const kids: Node[] = [h('p', 'panel-title', `${n.code} ${n.title}`), h('p', 'panel-goal', n.goal)];
    if (before.size) kids.push(links('ต้องรู้ก่อน', 'panel-before', pick(before)));
    if (after.size) kids.push(links('เรียนต่อได้', 'panel-after', pick(after)));
    kids.push(open);
    panel.replaceChildren(...kids);
  }

  buttons.forEach((b, id) => b.addEventListener('click', () => {
    select(id);
    // จอแคบแผงรายละเอียดอยู่ใต้แผนที่ เลื่อนให้เห็น
    if (panel.getBoundingClientRect().top >= field.getBoundingClientRect().bottom) panel.scrollIntoView({ block: 'nearest' });
  }));

  // เริ่มที่กล่องแรกที่ยังเรียนไม่จบ
  const { done } = read();
  const first = [...buttons].find(([, b]) => !b.classList.contains('external') && b.dataset.track!.split(' ').some((t) => !done[t]));
  select((first ?? [...buttons][0])[0]);

  new ResizeObserver(draw).observe(field);
  document.fonts.ready.then(draw);
  draw();
});
