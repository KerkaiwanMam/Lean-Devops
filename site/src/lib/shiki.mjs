// สองสีของธีม GitHub จางเกินเกณฑ์ contrast 4.5:1 บนพื้นของเว็บ
const readableColors = {
  span(node) {
    node.properties.style = node.properties.style
      ?.replace(/(--shiki-dark:)#6A737D/i, '$1#8C99A6')
      .replace(/(--shiki-light:)#E36209/i, '$1#B04700');
  },
};

// ใช้ทั้งโค้ดในบทเรียนและโค้ดที่ดึงมาแสดงในหน้าสถาปัตยกรรม
export const shikiOptions = {
  themes: { light: 'github-light', dark: 'github-dark' },
  defaultColor: false,
  transformers: [readableColors],
};
