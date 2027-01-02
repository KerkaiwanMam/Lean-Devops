// สร้างไฟล์ .apkg ของ Anki: zip ที่มีฐานข้อมูล SQLite (schema 11 ซึ่ง Anki ทุกรุ่นนำเข้าได้)
import { createHash } from 'node:crypto';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { crc32, deflateRawSync } from 'node:zlib';

const hash = (s) => parseInt(createHash('sha1').update(s).digest('hex').slice(0, 8), 16);
// เลขคงที่ตามชื่อ นำเข้าไฟล์ใหม่แล้วจึงปรับการ์ดเดิม ไม่สร้างซ้ำ
const stableId = (s) => 1_700_000_000_000 + hash(s);

const css = `.card { font-family: "IBM Plex Sans Thai Looped", "Noto Sans Thai", sans-serif; font-size: 20px; line-height: 1.7; text-align: left; max-width: 36em; margin: 0 auto; padding: 1em; }
.group { font-size: 15px; opacity: .7; }
.front { font-size: 1.15em; font-weight: 600; }
code { font-family: monospace; font-size: .9em; }
pre { overflow-x: auto; }
blockquote { margin-inline: 0; }`;

/**
 * @param {{ type: string, fields: string[], front: string, back: string,
 *   notes: { id: string, deck: string, tags: string[], values: string[] }[] }} deck
 */
export function buildApkg({ type, fields, front, back, notes }) {
  const now = Date.now();
  const sec = Math.floor(now / 1000);
  const modelId = stableId(`model:${type}`);
  const model = {
    id: modelId, name: type, type: 0, mod: sec, usn: -1, sortf: 0, did: 1, css, tags: [], vers: [],
    latexPre: '', latexPost: '', req: [[0, 'any', [0]]],
    flds: fields.map((name, ord) => ({ name, ord, sticky: false, rtl: false, font: 'Arial', size: 20, media: [] })),
    tmpls: [{ name: 'การ์ด', ord: 0, qfmt: front, afmt: back, did: null, bqfmt: '', bafmt: '' }],
  };
  const deck = (id, name) => ({
    id, name, mod: sec, usn: -1, desc: '', dyn: 0, conf: 1, collapsed: false, browserCollapsed: false, extendNew: 0, extendRev: 0,
    newToday: [0, 0], revToday: [0, 0], lrnToday: [0, 0], timeToday: [0, 0],
  });
  const decks = { 1: deck(1, 'Default') };
  for (const { deck: name } of notes) {
    const parts = name.split('::');
    parts.forEach((_, i) => { const n = parts.slice(0, i + 1).join('::'); decks[stableId(`deck:${n}`)] = deck(stableId(`deck:${n}`), n); });
  }
  const dconf = {
    1: {
      id: 1, name: 'Default', mod: 0, usn: 0, maxTaken: 60, autoplay: true, timer: 0, replayq: true, dyn: false,
      new: { bury: false, delays: [1, 10], initialFactor: 2500, ints: [1, 4, 0], order: 1, perDay: 20 },
      rev: { bury: false, ease4: 1.3, hardFactor: 1.2, ivlFct: 1, maxIvl: 36500, perDay: 200 },
      lapse: { delays: [10], leechAction: 1, leechFails: 8, minInt: 1, mult: 0 },
    },
  };

  const dir = mkdtempSync(join(tmpdir(), 'apkg-'));
  try {
    const file = join(dir, 'collection.anki2');
    const db = new DatabaseSync(file);
    db.exec(`
      CREATE TABLE col (id integer primary key, crt integer not null, mod integer not null, scm integer not null, ver integer not null, dty integer not null, usn integer not null, ls integer not null, conf text not null, models text not null, decks text not null, dconf text not null, tags text not null);
      CREATE TABLE notes (id integer primary key, guid text not null, mid integer not null, mod integer not null, usn integer not null, tags text not null, flds text not null, sfld integer not null, csum integer not null, flags integer not null, data text not null);
      CREATE TABLE cards (id integer primary key, nid integer not null, did integer not null, ord integer not null, mod integer not null, usn integer not null, type integer not null, queue integer not null, due integer not null, ivl integer not null, factor integer not null, reps integer not null, lapses integer not null, left integer not null, odue integer not null, odid integer not null, flags integer not null, data text not null);
      CREATE TABLE revlog (id integer primary key, cid integer not null, usn integer not null, ease integer not null, ivl integer not null, lastIvl integer not null, factor integer not null, time integer not null, type integer not null);
      CREATE TABLE graves (usn integer not null, oid integer not null, type integer not null);
      CREATE INDEX ix_notes_csum on notes (csum);
      CREATE INDEX ix_cards_nid on cards (nid);
      BEGIN`);
    db.prepare('INSERT INTO col VALUES (1, ?, ?, ?, 11, 0, 0, 0, ?, ?, ?, ?, ?)')
      .run(sec, now, now, JSON.stringify({ nextPos: notes.length + 1, curDeck: 1, activeDecks: [1], curModel: modelId }), JSON.stringify({ [modelId]: model }), JSON.stringify(decks), JSON.stringify(dconf), '{}');
    const addNote = db.prepare("INSERT INTO notes VALUES (?, ?, ?, ?, -1, ?, ?, ?, ?, 0, '')");
    const addCard = db.prepare("INSERT INTO cards VALUES (?, ?, ?, 0, ?, -1, 0, 0, ?, 0, 0, 0, 0, 0, 0, 0, 0, '')");
    notes.forEach((n, i) => {
      const id = stableId(`note:${n.id}`);
      const first = n.values[0].replace(/<[^>]+>/g, '');
      addNote.run(id, `lean-devops-${n.id}`, modelId, sec, ` ${n.tags.join(' ')} `, n.values.join('\x1f'), first, hash(first));
      addCard.run(id, id, stableId(`deck:${n.deck}`), sec, i + 1);
    });
    db.exec('COMMIT');
    db.close();
    return zip({ 'collection.anki2': readFileSync(file), media: Buffer.from('{}') });
  } finally {
    rmSync(dir, { recursive: true });
  }
}

function zip(files) {
  const body = [];
  const index = [];
  let offset = 0;
  for (const [name, data] of Object.entries(files)) {
    const packed = deflateRawSync(data);
    // ส่วนที่เหมือนกันของหัวไฟล์ทั้งสองแบบ: รุ่น, ธง, วิธีบีบอัด, เวลา, crc, ขนาด, ความยาวชื่อ
    const common = Buffer.alloc(26);
    common.writeUInt16LE(20, 0);
    common.writeUInt16LE(8, 4);
    common.writeUInt16LE(0x21, 8);
    common.writeUInt32LE(crc32(data), 10);
    common.writeUInt32LE(packed.length, 14);
    common.writeUInt32LE(data.length, 18);
    common.writeUInt16LE(name.length, 22);
    body.push(Buffer.from('PK\x03\x04'), common, Buffer.from(name), packed);
    const tail = Buffer.alloc(14);
    tail.writeUInt32LE(offset, 10);
    index.push(Buffer.from('PK\x01\x02\x14\x00'), common, tail, Buffer.from(name));
    offset += 30 + name.length + packed.length;
  }
  const directory = Buffer.concat(index);
  const end = Buffer.alloc(22);
  end.write('PK\x05\x06', 'latin1');
  end.writeUInt16LE(Object.keys(files).length, 8);
  end.writeUInt16LE(Object.keys(files).length, 10);
  end.writeUInt32LE(directory.length, 12);
  end.writeUInt32LE(offset, 16);
  return Buffer.concat([...body, directory, end]);
}
