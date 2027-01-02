// ปุ่มคัดลอกโค้ด และวาดแผนภาพ
document.querySelectorAll<HTMLPreElement>('.prose pre.astro-code').forEach((pre) => {
  const wrap = document.createElement('div');
  wrap.className = 'code';
  pre.replaceWith(wrap);
  const btn = document.createElement('button');
  btn.type = 'button';
  btn.textContent = 'คัดลอก';
  wrap.append(pre, btn);
  btn.addEventListener('click', async () => {
    try {
      // ตัวอย่างแบบ console มีผลลัพธ์ปนอยู่ คัดลอกเฉพาะคำสั่งที่ตามหลัง $
      const text = pre.textContent ?? '';
      await navigator.clipboard.writeText(pre.dataset.language === 'console' ? commands(text) : text);
      btn.textContent = 'คัดลอกแล้ว';
    } catch {
      btn.textContent = 'คัดลอกไม่ได้';
    }
    setTimeout(() => (btn.textContent = 'คัดลอก'), 1600);
  });
});

function commands(text: string) {
  const out: string[] = [];
  let more = false;
  for (const line of text.split('\n')) {
    if (line.startsWith('$ ')) out.push(line.slice(2));
    else if (more) out.push(line.replace(/^> /, ''));
    else continue;
    more = line.endsWith('\\');
  }
  return out.length ? out.join('\n') : text;
}

const figures = [...document.querySelectorAll<HTMLElement>('.diagram')];
if (figures.length) {
  const sources = figures.map((f) => f.querySelector('pre')!.textContent!);
  // ชื่อแผนภาพสำหรับโปรแกรมอ่านหน้าจอ ใช้หัวข้อที่แผนภาพอยู่
  const names = figures.map((f) => {
    let el: Element | null = f;
    while (el && !/^H[2-4]$/.test(el.tagName)) el = el.previousElementSibling;
    return `แผนภาพ: ${el?.textContent ?? document.querySelector('h1')!.textContent}`;
  });
  // ตัวหนังสือในแผนภาพสูง 16px ย่อได้ไม่ต่ำกว่านี้ (ราว 11px) เล็กกว่านี้อ่านไม่ออก
  const MIN_SCALE = 0.7;
  const widthOf = (svg: string) => Number(svg.match(/viewBox="[-\d.]+ [-\d.]+ ([\d.]+)/)?.[1] ?? 0);
  // แผนภาพที่ยังกว้างกว่าจอเลื่อนดูได้ จึงต้องใช้คีย์บอร์ดเลื่อนได้ด้วย
  const scrolls = new ResizeObserver((entries) => {
    for (const { target: f } of entries) {
      if (f.scrollWidth > f.clientWidth) f.setAttribute('tabindex', '0');
      else f.removeAttribute('tabindex');
    }
  });
  const draw = async () => {
    const { default: mermaid } = await import('mermaid');
    await document.fonts.load('16px "IBM Plex Sans Thai Looped"', 'กa').catch(() => {});
    const css = getComputedStyle(document.documentElement);
    const v = (name: string) => css.getPropertyValue(name).trim();
    mermaid.initialize({
      startOnLoad: false,
      theme: 'base',
      fontFamily: '"IBM Plex Sans Thai Looped", sans-serif',
      themeVariables: {
        darkMode: document.documentElement.dataset.theme !== 'day',
        background: v('--panel'), primaryColor: v('--raised'), primaryTextColor: v('--ink'), primaryBorderColor: v('--line-strong'),
        secondaryColor: v('--panel'), tertiaryColor: v('--panel'), lineColor: v('--muted'), textColor: v('--ink'),
        edgeLabelBackground: v('--panel'), clusterBkg: v('--bg'), clusterBorder: v('--line-strong'),
        noteBkgColor: v('--raised'), noteTextColor: v('--ink'), noteBorderColor: v('--accent'),
      },
    });
    for (const [i, f] of figures.entries()) {
      try {
        let { svg } = await mermaid.render(`diagram-${i}`, sources[i]);
        const style = getComputedStyle(f);
        const room = f.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
        // แนวนอนยาวเกินที่มี ลองวาดแนวตั้ง แคบกว่าจึงใช้
        if (widthOf(svg) * MIN_SCALE > room && /^\s*(flowchart|graph) LR/m.test(sources[i])) {
          const tall = await mermaid.render(`diagram-${i}`, sources[i].replace(/^(\s*(?:flowchart|graph)) LR/m, '$1 TB'));
          if (widthOf(tall.svg) < widthOf(svg)) svg = tall.svg;
        }
        f.innerHTML = svg;
        const el = f.querySelector('svg')!;
        el.setAttribute('aria-label', names[i]);
        el.style.minWidth = `${widthOf(svg) * MIN_SCALE}px`;
        scrolls.observe(f);
        f.dataset.drawn = '';
      } catch (err) {
        console.error('วาดแผนภาพไม่ได้', err);
      }
    }
  };
  draw();
  document.addEventListener('themechange', draw);
}
