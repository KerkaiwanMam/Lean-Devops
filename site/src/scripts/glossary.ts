// กรองตารางศัพท์ในหน้าเดิม ซ่อนหมวดที่ไม่มีคำตรง
import { find, normalize, termsOf } from '../lib/search';

const form = document.querySelector<HTMLFormElement>('#term-filter');
if (form) {
  const input = form.elements.namedItem('q') as HTMLInputElement;
  const count = document.querySelector<HTMLElement>('#term-count')!;
  const groups = [...document.querySelectorAll<HTMLElement>('.prose table')].map((table) => {
    const heading = table.previousElementSibling?.tagName === 'H2' ? (table.previousElementSibling as HTMLElement) : null;
    const rows = [...table.querySelectorAll<HTMLElement>('tbody tr')].map((el) => ({
      el, name: normalize(el.querySelector('td')!.textContent!).toLowerCase(), text: normalize(el.textContent!).toLowerCase(),
    }));
    return { table, heading, rows };
  });
  const apply = () => {
    const terms = termsOf(input.value);
    // มีชื่อศัพท์ที่ตรงก็แสดงแค่ชื่อที่ตรง ไม่มีจึงค้นในความหมาย
    const has = (text: string) => terms.every((t) => find(text, t) >= 0);
    const byName = groups.some((g) => g.rows.some((r) => has(r.name)));
    let n = 0;
    for (const { table, heading, rows } of groups) {
      let here = 0;
      for (const r of rows) {
        const ok = has(byName ? r.name : r.text);
        r.el.hidden = !ok;
        if (ok) here++;
      }
      table.hidden = !here;
      if (heading) heading.hidden = !here;
      n += here;
    }
    count.textContent = !n ? `ไม่พบ “${input.value.trim()}” ในพจนานุกรม` : `แสดง ${n} คำ`;
    history.replaceState(null, '', (input.value.trim() ? `?q=${encodeURIComponent(input.value.trim())}` : location.pathname) + location.hash);
  };
  form.hidden = false;
  form.addEventListener('submit', (e) => e.preventDefault());
  input.addEventListener('input', apply);
  // กดสารบัญไปหมวดที่ถูกกรองออก ให้กลับมาแสดงครบก่อน
  document.querySelectorAll('.toc a').forEach((a) => a.addEventListener('click', () => { input.value = ''; apply(); }));
  input.value = new URLSearchParams(location.search).get('q') ?? '';
  apply();
}
