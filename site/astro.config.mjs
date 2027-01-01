import { unified } from '@astrojs/markdown-remark';
import { defineConfig } from 'astro/config';
import { BASE } from './src/lib/data.mjs';
import { rehypeChecklist, remarkLesson } from './src/lib/remark-lesson.mjs';

// สองสีของธีม GitHub จางเกินเกณฑ์ contrast 4.5:1 บนพื้นของเว็บ
const readableColors = {
  span(node) {
    node.properties.style = node.properties.style
      ?.replace(/(--shiki-dark:)#6A737D/i, '$1#8C99A6')
      .replace(/(--shiki-light:)#E36209/i, '$1#B04700');
  },
};

export default defineConfig({
  site: 'https://kerkaiwanmam.github.io',
  base: BASE,
  trailingSlash: 'always',
  markdown: {
    processor: unified({ remarkPlugins: [remarkLesson], rehypePlugins: [rehypeChecklist] }),
    shikiConfig: {
      themes: { light: 'github-light', dark: 'github-dark' },
      defaultColor: false,
      langAlias: { promql: 'text' },
      transformers: [readableColors],
    },
  },
  // แก้บทเรียนนอกโฟลเดอร์ site แล้วให้ dev server อ่านได้
  vite: { server: { fs: { allow: ['..'] } } },
});
