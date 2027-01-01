const root = document.documentElement;

function bind(attr: 'themeChoice' | 'sizeChoice', key: string, apply: (v: string) => void, current: () => string) {
  const name = attr === 'themeChoice' ? 'data-theme-choice' : 'data-size-choice';
  const buttons = [...document.querySelectorAll<HTMLButtonElement>(`[${name}]`)];
  const paint = () => buttons.forEach((b) => b.setAttribute('aria-pressed', String(b.dataset[attr] === current())));
  buttons.forEach((b) =>
    b.addEventListener('click', () => {
      apply(b.dataset[attr]!);
      try { localStorage.setItem(key, b.dataset[attr]!); } catch {}
      paint();
    }),
  );
  paint();
}

bind('themeChoice', 'lean-devops-theme', (v) => {
  root.dataset.theme = v;
  document.dispatchEvent(new Event('themechange'));
}, () => root.dataset.theme ?? 'night');
bind('sizeChoice', 'lean-devops-size', (v) => {
  root.dataset.size = v;
  window.dispatchEvent(new Event('resize'));
}, () => root.dataset.size ?? 'md');

// เมนูปิดเองเมื่อกดที่อื่นหรือกด Esc
const menu = document.querySelector<HTMLDetailsElement>('#menu');
document.addEventListener('click', (e) => {
  const t = e.target as Element;
  if (menu?.open && (!menu.contains(t) || t.closest('.menu-panel a'))) menu.open = false;
});
document.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape' || !menu?.open) return;
  menu.open = false;
  menu.querySelector('summary')!.focus();
});
