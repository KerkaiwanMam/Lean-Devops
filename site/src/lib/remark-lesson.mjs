// ปรับ Markdown ของ repo ให้ใช้บนเว็บได้ โดยไม่แก้ไฟล์ต้นฉบับ
import { existsSync, statSync } from 'node:fs';
import { dirname, relative, resolve } from 'node:path';
import { visit } from 'unist-util-visit';
import { chapters, chapterUrl, docs, docUrl, GITHUB, lessonUrl, repoDir } from './data.mjs';

const overviews = new Map(chapters.filter((c) => c.overview).map((c) => [`lessons/${c.overview}.md`, c]));

const textOf = (node) => node.value ?? (node.children ?? []).map(textOf).join('');
const escapeHtml = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

function webUrl(url, file) {
  if (/^([a-z]+:|#)/i.test(url)) return url;
  const [path, hash] = url.split('#');
  const full = resolve(dirname(file), path);
  const target = relative(repoDir, full);
  const suffix = hash ? `#${hash}` : '';
  if (target.startsWith('..') || !existsSync(full)) throw new Error(`ลิงก์เสีย: ${url} ใน ${relative(repoDir, file)}`);
  if (overviews.has(target)) return chapterUrl(overviews.get(target)) + suffix;
  if (docs[target]) return docUrl(docs[target]) + suffix;
  if (target.startsWith('lessons/') && target.endsWith('.md')) return lessonUrl(target.slice(8, -3)) + suffix;
  return `${GITHUB}/${statSync(full).isDirectory() ? 'tree' : 'blob'}/HEAD/${target}${suffix}`;
}

export function remarkLesson() {
  return (tree, file) => {
    // ชื่อเรื่องและปุ่มก่อนหน้า/ถัดไป เว็บแสดงเองแล้ว
    if (tree.children[0]?.type === 'heading' && tree.children[0].depth === 1) tree.children.shift();
    // เป้าหมายของบทอยู่ในหัวหน้าบทแล้ว
    if (overviews.has(relative(repoDir, file.path))) {
      tree.children = tree.children.filter((n) => !(n.type === 'paragraph' && textOf(n).startsWith('เป้าหมาย:')));
    }
    const last = tree.children.at(-1);
    if (file.path.includes('/lessons/') && last?.type === 'paragraph' && /^(←|บท \d+ ·)|→$/.test(textOf(last).trim())) {
      tree.children.pop();
    }

    visit(tree, ['link', 'definition', 'image'], (node) => {
      node.url = webUrl(node.url, file.path);
    });

    visit(tree, 'code', (node, index, parent) => {
      if (node.lang !== 'mermaid') return;
      parent.children[index] = {
        type: 'html',
        value: `<figure class="diagram"><pre class="diagram-source" tabindex="0">${escapeHtml(node.value)}</pre></figure>`,
      };
    });
  };
}

// ช่อง [ ] ในเนื้อหาเป็นเครื่องหมายหัวข้อ กดไม่ได้ จึงไม่ให้โปรแกรมอ่านหน้าจออ่านเป็นปุ่ม
export function rehypeChecklist() {
  return (tree) => {
    visit(tree, 'element', (node) => {
      if (node.tagName !== 'input' || node.properties.type !== 'checkbox') return;
      node.tagName = 'span';
      node.properties = { className: ['tickbox', ...(node.properties.checked ? ['ticked'] : [])], ariaHidden: 'true' };
    });
  };
}
