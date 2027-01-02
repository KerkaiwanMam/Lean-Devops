// ดึงผลล่าสุดของ lab และตัวตรวจลิงก์จาก GitHub Actions มาเก็บใน data/status.json ก่อน build
// ดึงไม่ได้ไม่ถือว่าพัง เว็บยังเผยแพร่ได้ หน้าสถานะจะบอกว่าไม่มีข้อมูล
import { execFileSync } from 'node:child_process';
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { GITHUB, labs } from '../src/lib/data.mjs';

const api = `${GITHUB.replace('github.com', 'api.github.com/repos')}`;
const token = process.env.GITHUB_TOKEN;
const get = async (path) => {
  const res = await fetch(path.startsWith('http') ? path : api + path, {
    headers: { accept: 'application/vnd.github+json', ...(token && { authorization: `Bearer ${token}` }) },
    signal: AbortSignal.timeout(20_000),
  });
  if (!res.ok) throw new Error(`${path}: HTTP ${res.status}`);
  return res;
};
const json = async (path) => (await get(path)).json();

async function latest(workflow, branch) {
  const { workflow_runs: runs } = await json(`/actions/workflows/${workflow}.yml/runs?branch=${encodeURIComponent(branch)}&status=completed&per_page=50`);
  // ชื่อ branch ตรงกันไม่พอ PR จาก fork ตั้งชื่อ branch ซ้ำได้ จึงต้องมาจาก repo นี้ด้วย
  // งานที่ถูกยกเลิกไม่ได้บอกว่าผ่านหรือไม่ผ่าน
  return runs.find((r) => r.event !== 'pull_request' && r.head_repository?.full_name === r.repository.full_name && ['success', 'failure', 'timed_out', 'startup_failure'].includes(r.conclusion));
}

async function latestRefs(branch) {
  const run = await latest('refs', branch);
  const artifact = run && (await json(`/actions/runs/${run.id}/artifacts`)).artifacts.find((a) => a.name === 'refs' && !a.expired);
  if (!artifact) return null;
  const zip = join(mkdtempSync(join(tmpdir(), 'refs-')), 'refs.zip');
  writeFileSync(zip, Buffer.from(await (await get(artifact.archive_download_url)).arrayBuffer()));
  return { at: run.updated_at, url: run.html_url, ...JSON.parse(execFileSync('unzip', ['-p', zip, 'refs.json'], { encoding: 'utf8' })) };
}

try {
  const { default_branch: branch } = await json('');
  const workflows = [...new Set(Object.values(labs).flatMap((l) => l.ci ?? []).map((c) => c.split('/')[0]))];
  const runs = Object.fromEntries(
    (await Promise.all(workflows.map(async (name) => {
      const run = await latest(name, branch);
      if (!run) return null;
      const { jobs } = await json(`/actions/runs/${run.id}/jobs?per_page=100`);
      return [name, {
        ok: run.conclusion === 'success', at: run.updated_at, url: run.html_url,
        jobs: jobs.filter((j) => j.conclusion !== 'skipped').map((j) => ({ name: j.name, ok: j.conclusion === 'success' })),
      }];
    }))).filter(Boolean),
  );

  // ผลลิงก์ดึงไม่ได้ ต้องไม่ทำให้ผล lab หายไปด้วย
  const refs = await latestRefs(branch).catch((e) => console.warn(`::warning::ดึงผลตรวจลิงก์ไม่ได้: ${e.message}`));
  writeFileSync('data/status.json', JSON.stringify({ at: new Date().toISOString(), runs, refs: refs ?? null }, null, 2));
  console.log(`ผล CI: ${Object.keys(runs).length} จาก ${workflows.length} workflow, ผลตรวจลิงก์: ${refs ? `${refs.total} ลิงก์` : 'ยังไม่มี'}`);
} catch (e) {
  console.warn(`::warning::ดึงผล CI ไม่ได้: ${e.message}`);
}
