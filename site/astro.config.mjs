import { unified } from '@astrojs/markdown-remark';
import { defineConfig } from 'astro/config';
import { BASE, SITE } from './src/lib/data.mjs';
import { rehypeChecklist, remarkLesson } from './src/lib/remark-lesson.mjs';
import { shikiOptions } from './src/lib/shiki.mjs';

export default defineConfig({
  site: SITE,
  base: BASE,
  trailingSlash: 'always',
  markdown: {
    processor: unified({ remarkPlugins: [remarkLesson], rehypePlugins: [rehypeChecklist] }),
    shikiConfig: {
      ...shikiOptions,
      langAlias: { promql: 'text' },
    },
  },
  // แก้บทเรียนนอกโฟลเดอร์ site แล้วให้ dev server อ่านได้
  vite: { server: { fs: { allow: ['..'] } } },
});
