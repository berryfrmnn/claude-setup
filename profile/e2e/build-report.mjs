#!/usr/bin/env node
// Builds <report-folder>/index.html from report.json (meta, tasks, regressions) and results/*.json (recorder output).
// Usage: node build-report.mjs <report-folder>
import { readFileSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import { join, resolve } from 'node:path';

const out = resolve(process.argv[2] ?? '.');
const metaFile = join(out, 'report.json');
if (!existsSync(metaFile)) { console.error(`Missing ${metaFile}. See README.md for its shape.`); process.exit(1); }
const meta = JSON.parse(readFileSync(metaFile, 'utf8'));
// Labels in Indonesian when report.json sets lang "id"; technical terms and status badges stay English.
const ID = {"Previous screenshot": "Screenshot sebelumnya","Next screenshot": "Screenshot berikutnya","Close": "Tutup","Report": "Laporan","Summary": "Ringkasan","Needs attention": "Perlu perhatian","Decisions the agent made": "Keputusan yang diambil agent","Database indexes": "Index database","Tasks and AC coverage": "Cakupan task dan AC","Scenarios": "Skenario","Problems found": "Masalah yang ditemukan","Regression catalog": "Katalog regresi","Needs attention (tech lead, VP, CTO, stakeholders)": "Perlu perhatian (tech lead, VP, CTO, stakeholder)","Step": "Langkah","Expected": "Hasil yang diharapkan","Actual": "Hasil sebenarnya","Result": "Hasil","Verified by": "Diverifikasi lewat","Screenshot": "Screenshot","For": "Untuk","Level": "Level","What": "Apa","Why it matters": "Kenapa penting","Action needed": "Tindakan yang dibutuhkan","Decision": "Keputusan","Why": "Alasan","Alternative rejected": "Alternatif yang ditolak","Impact": "Dampak","How to reverse": "Cara membatalkan","Your action": "Tindakanmu","Table or collection": "Tabel atau collection","Index": "Index","Query it serves": "Query yang dilayani","Local / dev": "Local / dev","Staging": "Staging","Production": "Production","Created by": "Dibuat oleh","Task": "Task","AC": "AC","Acceptance criterion (as written)": "Acceptance criterion (sesuai tulisan)","Proven by": "Dibuktikan oleh","Case types": "Jenis case","Status": "Status","Scenario": "Skenario","Kind": "Jenis","Detail": "Detail","Bug": "Bug","Trigger": "Pemicu","Symptom": "Gejala","Root cause": "Akar masalah","Expected behavior": "Perilaku yang benar","steps passed": "langkah lolos","steps failed": "langkah gagal","steps skipped": "langkah dilewati","console / request problems": "masalah console / request","acceptance criteria proven": "acceptance criteria terbukti","Nothing needs a decision or follow-up from leadership.": "Tidak ada yang perlu diputuskan atau ditindaklanjuti oleh leadership.","Choices taken without asking. Review each one: the last column says what is expected from you.": "Pilihan yang diambil tanpa bertanya. Tinjau satu per satu: kolom terakhir menyebut apa yang diharapkan darimu.","The agent made no decision on its own: every choice was the user's.": "Agent tidak mengambil keputusan sendiri: semua pilihan dari user.","This work adds or changes no database query that needs an index.": "Pekerjaan ini tidak menambah atau mengubah query database yang butuh index.","No tracker task was given for this work. Criteria were derived from the request.": "Tidak ada task tracker untuk pekerjaan ini. Kriteria diturunkan dari permintaan.","No console error and no unexpected 4xx/5xx response during the run.": "Tidak ada error console dan tidak ada response 4xx/5xx yang tidak terduga selama run.","No bug was fixed during this work.": "Tidak ada bug yang diperbaiki dalam pekerjaan ini.","Branch not recorded": "Branch tidak dicatat","none": "tidak ada","no scenario": "tidak ada skenario","Detail:": "Detail:","Environment": "Environment","Date": "Tanggal","Build": "Build","Tester": "Tester","Evidence": "Bukti","scenarios": "skenario","All": "Semua","Positive": "Positive","Negative": "Negative","Edge": "Edge","Failed": "Gagal","E2E Report": "Laporan E2E"};
const T = (text) => (meta.lang === 'id' && ID[text]) || text;
const resultsDir = join(out, 'results');
const scenarios = (existsSync(resultsDir) ? readdirSync(resultsDir) : []).filter((f) => f.endsWith('.json')).sort()
  .map((f) => JSON.parse(readFileSync(join(resultsDir, f), 'utf8')));
if (!scenarios.length) { console.error(`No results in ${resultsDir}. Run the scenario files first.`); process.exit(1); }

// Media stays out of git. When it is uploaded to object storage, report.json sets mediaBaseUrl and every media path points there.
const mediaUrl = (path) => (meta.mediaBaseUrl ? `${meta.mediaBaseUrl.replace(/\/$/, '')}/${path.replace(/^media\//, '')}` : path);
const e = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const mmss = (t) => `${String(Math.floor(t / 60)).padStart(2, '0')}:${String(Math.floor(t % 60)).padStart(2, '0')}`;
const allSteps = scenarios.flatMap((s) => s.steps.map((st) => ({ ...st, scenario: s })));
const count = (v) => allSteps.filter((s) => s.pass === v).length;
const total = { pass: count(true), fail: count(false), skip: count(null) };
const problems = scenarios.flatMap((s) => s.problems.map((p) => ({ ...p, scenario: s })));
const badge = (pass) => pass === true ? '<span class="b ok">PASS</span>' : pass === false ? '<span class="b bad">FAIL</span>' : '<span class="b skip">SKIP</span>';
const scenarioStatus = (s) => s.fatal || s.steps.some((x) => x.pass === false) ? false : s.steps.every((x) => x.pass === null) ? null : true;
const taskLink = (t) => t.url ? `<a href="${e(t.url)}" target="_blank" rel="noopener">${e(t.id)}</a>` : e(t.id);

// AC coverage: a step proves an AC by listing its key, "<task id>#AC<number>".
const coverage = (meta.tasks ?? []).flatMap((task) => (task.ac ?? []).map((text, i) => {
  const key = `${task.id}#AC${i + 1}`;
  const hits = allSteps.filter((s) => s.ac.includes(key));
  const types = [...new Set(hits.map((h) => h.scenario.type))];
  const status = !hits.length ? 'gap' : hits.some((h) => h.pass === false) ? 'fail' : hits.some((h) => h.pass === true) ? 'pass' : 'skip';
  return { task, key, n: i + 1, text, hits, types, status };
}));
const idxBadge = (v) => v === 'exists' ? '<span class="b ok">EXISTS</span>' : v === 'needed' ? '<span class="b bad">NEEDED</span>' : v === 'requested' ? '<span class="b gap">REQUESTED</span>' : '<span class="b skip">NOT CHECKED</span>';
const covBadge = { pass: '<span class="b ok">PROVEN</span>', fail: '<span class="b bad">FAILED</span>', skip: '<span class="b skip">SKIPPED</span>', gap: '<span class="b gap">NO SCENARIO</span>' };

const css = `
:root{--bg:#f6f7f9;--card:#fff;--ink:#1c2430;--mute:#5b6675;--line:#e2e6ec;--brand:#2563eb;--ok:#15803d;--okbg:#dcfce7;--bad:#b91c1c;--badbg:#fee2e2;--warn:#92400e;--warnbg:#fef3c7;--skipbg:#e5e7eb}
*{box-sizing:border-box}html{scroll-behavior:smooth}
body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif}
a{color:var(--brand)}
.layout{display:grid;grid-template-columns:250px minmax(0,1fr);max-width:1400px;margin:0 auto}
.toc{position:sticky;top:0;align-self:start;height:100vh;overflow:auto;padding:24px 16px;border-right:1px solid var(--line);font-size:13.5px}
.toc b{display:block;margin:14px 0 6px;color:var(--mute);font-size:11.5px;letter-spacing:.06em;text-transform:uppercase}
.toc a{display:block;padding:5px 8px;border-radius:6px;color:var(--ink);text-decoration:none}
.toc a:hover{background:#e8edf5}
main{padding:32px 36px 80px;min-width:0}
h1{font-size:28px;margin:0 0 6px}h2{font-size:20px;margin:44px 0 14px;padding-top:8px}h3{font-size:16px;margin:0 0 4px}
.lede{color:var(--mute);margin:0 0 14px}
.chips{display:flex;flex-wrap:wrap;gap:8px}.chip{background:var(--card);border:1px solid var(--line);border-radius:999px;padding:3px 12px;font-size:13px}
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin-top:18px}
.stat{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:14px 16px}.stat b{display:block;font-size:26px;line-height:1.1}.stat span{color:var(--mute);font-size:13px}
.stat.ok b{color:var(--ok)}.stat.bad b{color:var(--bad)}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:18px 20px;margin-bottom:18px}
table{width:100%;border-collapse:collapse;font-size:14px}th,td{text-align:left;vertical-align:top;padding:9px 10px;border-bottom:1px solid var(--line)}
th{font-size:12px;color:var(--mute);text-transform:uppercase;letter-spacing:.04em;background:#fafbfc}
.tablewrap{overflow-x:auto;border:1px solid var(--line);border-radius:12px;background:var(--card)}
.b{display:inline-block;border-radius:6px;padding:1px 8px;font-size:11.5px;font-weight:700;letter-spacing:.03em;white-space:nowrap}
.b.ok{background:var(--okbg);color:var(--ok)}.b.bad{background:var(--badbg);color:var(--bad)}.b.skip{background:var(--skipbg);color:#374151}.b.gap{background:var(--warnbg);color:var(--warn)}
.b.lv-blocker{background:var(--badbg);color:var(--bad)}.b.lv-decision{background:var(--warnbg);color:var(--warn)}.b.lv-info{background:#dbeafe;color:#1d4ed8}
.b.act-none{background:var(--skipbg);color:#374151}.b.act-confirm{background:#dbeafe;color:#1d4ed8}.b.act-decide{background:var(--warnbg);color:var(--warn)}
.branches{margin:0 0 12px}.chip.branch{display:inline-flex;align-items:center;gap:6px;border:0;padding:5px 12px;font-size:13px;background:#ede9fe;color:#5b21b6}.chip.branch b{text-transform:uppercase;font-size:10.5px;letter-spacing:.06em;opacity:.8}.chip.branch code{background:none;color:inherit;font-weight:700;font-size:13px;padding:0}.chip.branch.r-feature{background:#ede9fe;color:#5b21b6}.chip.branch.r-dev{background:#dbeafe;color:#1d4ed8}.chip.branch.r-staging{background:#fef3c7;color:#92400e}.chip.branch.r-production{background:#dcfce7;color:#15803d}.chip.gapchip{background:var(--warnbg);color:var(--warn)}
.b.t-positive{background:#dbeafe;color:#1d4ed8}.b.t-negative{background:#fae8ff;color:#86198f}.b.t-edge{background:#ffedd5;color:#9a3412}
.filters{display:flex;flex-wrap:wrap;gap:8px;margin:0 0 16px}.filters button{font:inherit;font-size:13px;border:1px solid var(--line);background:var(--card);border-radius:999px;padding:5px 14px;cursor:pointer}
.filters button[aria-pressed=true]{background:var(--ink);color:#fff;border-color:var(--ink)}
.scenario header{display:flex;flex-wrap:wrap;align-items:center;gap:10px;margin-bottom:12px}
.player{display:grid;grid-template-columns:minmax(0,1fr) 300px;gap:16px;margin-bottom:16px}
video{width:100%;border-radius:10px;background:#000;display:block}
.chapters{list-style:none;margin:0;padding:0;max-height:420px;overflow:auto;border:1px solid var(--line);border-radius:10px}
.chapters button{display:flex;gap:8px;width:100%;text-align:left;font:inherit;font-size:13px;border:0;border-bottom:1px solid var(--line);background:none;padding:8px 10px;cursor:pointer}
.chapters button:hover{background:#f1f5f9}.chapters button.now{background:#dbeafe}
.chapters time{color:var(--mute);font-variant-numeric:tabular-nums}
.thumb{width:150px;padding:0;background:none;border-radius:6px;border:1px solid var(--line);cursor:zoom-in;display:block;overflow:hidden}.thumb img{display:block;width:100%}
.ac{display:inline-block;background:#eef2ff;color:#3730a3;border-radius:5px;padding:0 6px;font-size:12px;margin:0 4px 2px 0;white-space:nowrap}
.viewer{width:100vw;height:100dvh;max-width:none;max-height:none;padding:16px;border:0;background:none;color:#fff;cursor:zoom-out}
.viewer::backdrop{background:rgba(0,0,0,.92)}
.viewer[open]{display:flex;flex-direction:column;align-items:center;gap:12px}
.viewer header{display:flex;align-items:center;gap:12px;width:100%;max-width:960px}
.viewer .where{flex:1;min-width:0;font-size:13px;color:#cbd5e1;overflow-wrap:anywhere}.viewer .where b{display:block;font-size:15px;color:#fff}
.viewer .count{font-size:13px;color:#cbd5e1;font-variant-numeric:tabular-nums;white-space:nowrap}
.viewer button{flex:none;display:grid;place-items:center;width:48px;height:48px;border:0;border-radius:50%;background:#fff;color:var(--ink);cursor:pointer;box-shadow:0 2px 10px rgba(0,0,0,.35)}
.viewer button:hover:not(:disabled){background:#dbeafe}.viewer button:disabled{opacity:.3;cursor:default}.viewer button:focus-visible{outline:3px solid #60a5fa;outline-offset:2px}
.viewer .close{width:40px;height:40px}
.viewer .stage{flex:1;min-height:0;width:100%;display:flex;align-items:center;justify-content:center}
.viewer .stage button{position:fixed;top:calc(50% - 24px);left:16px}.viewer .stage .next{left:auto;right:16px}
.viewer .stage img{display:block;min-width:0;max-width:calc(100% - 136px);max-height:100%;object-fit:contain;border-radius:8px}
.viewer dl{display:grid;grid-template-columns:1fr 1fr;gap:16px;width:100%;max-width:960px;max-height:30%;overflow:auto;margin:0;padding:14px 16px;border-radius:10px;background:var(--card);color:var(--ink);cursor:auto}
.viewer dt{font-size:12px;font-weight:700;color:var(--mute);margin-bottom:2px}.viewer dd{margin:0;overflow-wrap:anywhere}
@media(max-width:640px){.viewer{padding:12px}.viewer .stage img{max-width:100%}.viewer .stage button{left:12px;width:44px;height:44px}.viewer .stage .next{left:auto;right:12px}}
.empty{color:var(--mute);font-style:italic}
@media(max-width:980px){.layout{grid-template-columns:1fr}.toc{display:none}.player{grid-template-columns:1fr}main{padding:20px 16px 60px}}
`;

const stepRow = (s, st) => `<tr>
  <td>${st.n}</td>
  <td><b>${e(st.title)}</b><br>${st.ac.map((a) => `<span class="ac">${e(a)}</span>`).join('')}</td>
  <td>${e(st.expected)}</td>
  <td>${e(st.actual)}</td>
  <td>${badge(st.pass)}</td>
  <td>${e(st.verifiedBy)}</td>
  <td>${st.screenshot ? `<button type="button" class="thumb"><img loading="lazy" src="${e(mediaUrl(st.screenshot))}" alt="${T("Step")} ${st.n}: ${e(st.title)}"></button>` : `<span class="empty">${T("none")}</span>`}</td>
</tr>`;

const scenarioHtml = (s) => `<article class="card scenario" id="s-${e(s.id)}" data-type="${e(s.type)}" data-failed="${scenarioStatus(s) === false}">
  <header><h3>${e(s.id)} · ${e(s.title)}</h3><span class="b t-${e(s.type)}">${e(s.type.toUpperCase())}</span>${badge(scenarioStatus(s))}<span class="chip">${mmss(s.duration)}</span></header>
  ${s.fatal ? `<p><span class="b bad">SCENARIO ERROR</span> ${e(s.fatal)}</p>` : ''}
  ${s.video ? `<div class="player">
    <video controls playsinline preload="metadata" aria-label="Video: ${e(s.title)}"><source src="${e(mediaUrl(s.video))}" type="video/webm"></video>
    <ol class="chapters" aria-label="Video chapters">${s.steps.map((st) => `<li><button type="button" data-seek="${st.t}"><time>${mmss(st.t)}</time><span>${st.n}. ${e(st.title)}</span>${badge(st.pass)}</button></li>`).join('')}</ol>
  </div>` : ''}
  <div class="tablewrap"><table><thead><tr><th>#</th><th>${T("Step")}</th><th>${T("Expected")}</th><th>${T("Actual")}</th><th>${T("Result")}</th><th>${T("Verified by")}</th><th>${T("Screenshot")}</th></tr></thead>
  <tbody>${s.steps.map((st) => stepRow(s, st)).join('')}</tbody></table></div>
</article>`;

const html = `<!doctype html>
<html lang="${e(meta.lang ?? 'en')}"><head><meta charset="utf-8"><meta name="generator" content="claude-setup e2e-report"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${T('E2E Report')} · ${e(meta.title)}</title><style>${css}</style></head><body><div class="layout">
<nav class="toc" aria-label="Contents">
  <b>${T("Report")}</b><a href="#summary">${T("Summary")}</a><a href="#attention">${T("Needs attention")}</a><a href="#agent-decisions">${T("Decisions the agent made")}</a><a href="#indexes">${T("Database indexes")}</a><a href="#coverage">${T("Tasks and AC coverage")}</a><a href="#scenarios">${T("Scenarios")}</a><a href="#problems">${T("Problems found")}</a><a href="#regressions">${T("Regression catalog")}</a>
  <b>${T("Scenarios")}</b>${scenarios.map((s) => `<a href="#s-${e(s.id)}">${e(s.id)} · ${e(s.title)}</a>`).join('')}
</nav>
<main>
<header id="summary">
  <h1>${T('E2E Report')} · ${e(meta.title)}</h1>
  <p class="lede">${e(meta.summary ?? '')}</p>
  <div class="chips branches" aria-label="Branches">${(meta.branches ?? []).map((b) => `<span class="chip branch r-${e(String(b.role ?? 'branch').toLowerCase().replace(/[^a-z]/g, ''))}"><svg viewBox="0 0 16 16" width="13" height="13" aria-hidden="true"><path fill="currentColor" d="M5 3.25a1.75 1.75 0 1 0-2.5 1.58v6.34a1.75 1.75 0 1 0 1.5 0V8.5h4.25A2.75 2.75 0 0 0 11 5.83a1.75 1.75 0 1 0-1.5-.02A1.25 1.25 0 0 1 8.25 7H4V4.83c.6-.28 1-.88 1-1.58Z"/></svg><b>${e(b.role ?? 'branch')}</b><code>${e(b.name)}</code></span>`).join('') || `<span class="chip gapchip">${T("Branch not recorded")}</span>`}</div>
  <div class="chips">
    ${[[T('Environment'), meta.environment], [T('Date'), meta.date], [T('Build'), meta.build], [T('Tester'), meta.tester], [T('Evidence'), meta.evidence]].filter(([, v]) => v).map(([k, v]) => `<span class="chip"><b>${k}:</b> ${e(v)}</span>`).join('')}
  </div>
  <div class="stats">
    <div class="stat"><b>${scenarios.length}</b><span>${T('scenarios')} (${['positive', 'negative', 'edge'].map((t) => `${scenarios.filter((s) => s.type === t).length} ${t}`).join(', ')})</span></div>
    <div class="stat ok"><b>${total.pass}</b><span>${T("steps passed")}</span></div>
    <div class="stat ${total.fail ? 'bad' : ''}"><b>${total.fail}</b><span>${T("steps failed")}</span></div>
    <div class="stat"><b>${total.skip}</b><span>${T("steps skipped")}</span></div>
    <div class="stat ${problems.length ? 'bad' : ''}"><b>${problems.length}</b><span>${T("console / request problems")}</span></div>
    <div class="stat ${coverage.some((c) => c.status !== 'pass') ? 'bad' : 'ok'}"><b>${coverage.filter((c) => c.status === 'pass').length}/${coverage.length}</b><span>${T("acceptance criteria proven")}</span></div>
  </div>
</header>

<h2 id="attention">${T("Needs attention (tech lead, VP, CTO, stakeholders)")}</h2>
${(meta.attention ?? []).length ? `<div class="tablewrap"><table><thead><tr><th>${T("For")}</th><th>${T("Level")}</th><th>${T("What")}</th><th>${T("Why it matters")}</th><th>${T("Action needed")}</th></tr></thead><tbody>
${meta.attention.map((a) => `<tr><td><b>${e(a.audience)}</b></td><td><span class="b lv-${e(a.level ?? 'info')}">${e((a.level ?? 'info').toUpperCase())}</span></td><td>${e(a.title)}</td><td>${e(a.detail)}</td><td>${e(a.action)}</td></tr>`).join('')}</tbody></table></div>`
  : `<p class="empty">${T("Nothing needs a decision or follow-up from leadership.")}</p>`}

<h2 id="agent-decisions">${T("Decisions the agent made")}</h2>
${(meta.agentDecisions ?? []).length ? `<p class="lede">${T("Choices taken without asking. Review each one: the last column says what is expected from you.")}</p>
<div class="tablewrap"><table><thead><tr><th>#</th><th>${T("Decision")}</th><th>${T("Why")}</th><th>${T("Alternative rejected")}</th><th>${T("Impact")}</th><th>${T("How to reverse")}</th><th>${T("Your action")}</th></tr></thead><tbody>
${meta.agentDecisions.map((d, i) => `<tr><td>D${i + 1}</td><td><b>${e(d.title)}</b></td><td>${e(d.reason)}</td><td>${e(d.alternative)}</td><td>${e(d.impact)}</td><td>${e(d.reverse)}</td><td><span class="b act-${e(d.action ?? 'none')}">${e((d.action ?? 'none').toUpperCase())}</span></td></tr>`).join('')}</tbody></table></div>`
  : `<p class="empty">${T("The agent made no decision on its own: every choice was the user's.")}</p>`}

<h2 id="indexes">${T("Database indexes")}</h2>
${(meta.indexes ?? []).length ? `<div class="tablewrap"><table><thead><tr><th>${T("Table or collection")}</th><th>${T("Index")}</th><th>${T("Query it serves")}</th><th>${T("Local / dev")}</th><th>${T("Staging")}</th><th>${T("Production")}</th><th>${T("Created by")}</th></tr></thead><tbody>
${meta.indexes.map((x) => `<tr><td><code>${e(x.table)}</code></td><td><code>${e(x.index)}</code></td><td>${e(x.query)}</td>${['dev', 'staging', 'production'].map((env) => `<td>${idxBadge(x[env])}</td>`).join('')}<td>${e(x.owner)}</td></tr>`).join('')}</tbody></table></div>
<p class="lede">${T('Detail:')} ${e(meta.indexDoc ?? 'docs/db-index/<feature>.md')}</p>`
  : `<p class="empty">${T("This work adds or changes no database query that needs an index.")}</p>`}

<h2 id="coverage">${T("Tasks and AC coverage")}</h2>
${coverage.length ? `<div class="tablewrap"><table><thead><tr><th>${T("Task")}</th><th>${T("AC")}</th><th>${T("Acceptance criterion (as written)")}</th><th>${T("Proven by")}</th><th>${T("Case types")}</th><th>${T("Status")}</th></tr></thead><tbody>
${coverage.map((c) => `<tr><td>${taskLink(c.task)}<br><small>${e(c.task.title)}</small></td><td>AC${c.n}</td><td>${e(c.text)}</td>
<td>${c.hits.length ? [...new Set(c.hits.map((h) => h.scenario.id))].map((id) => `<a href="#s-${e(id)}">${e(id)}</a>`).join(', ') : `<span class="empty">${T("no scenario")}</span>`}</td>
<td>${c.types.map((t) => `<span class="b t-${e(t)}">${e(t.toUpperCase())}</span>`).join(' ')}</td><td>${covBadge[c.status]}</td></tr>`).join('')}
</tbody></table></div>` : `<p class="empty">${T("No tracker task was given for this work. Criteria were derived from the request.")}</p>`}

<h2 id="scenarios">${T("Scenarios")}</h2>
<div class="filters" role="group" aria-label="Filter scenarios">
  ${['all', 'positive', 'negative', 'edge', 'failed'].map((f, i) => `<button type="button" data-filter="${f}" aria-pressed="${i === 0}">${T(f[0].toUpperCase() + f.slice(1))}</button>`).join('')}
</div>
${scenarios.map(scenarioHtml).join('\n')}

<h2 id="problems">${T("Problems found")}</h2>
${problems.length ? `<div class="tablewrap"><table><thead><tr><th>${T("Scenario")}</th><th>${T("Step")}</th><th>${T("Kind")}</th><th>${T("Detail")}</th></tr></thead><tbody>
${problems.map((p) => `<tr><td><a href="#s-${e(p.scenario.id)}">${e(p.scenario.id)}</a></td><td>${p.step}</td><td>${e(p.kind)}</td><td><code>${e(p.text)}</code></td></tr>`).join('')}</tbody></table></div>`
  : `<p class="empty">${T("No console error and no unexpected 4xx/5xx response during the run.")}</p>`}

<h2 id="regressions">${T("Regression catalog")}</h2>
${(meta.regressions ?? []).length ? `<div class="tablewrap"><table><thead><tr><th>${T("Bug")}</th><th>${T("Trigger")}</th><th>${T("Symptom")}</th><th>${T("Root cause")}</th><th>${T("Expected behavior")}</th><th>${T("Scenario")}</th></tr></thead><tbody>
${meta.regressions.map((r) => `<tr><td>${e(r.title)}</td><td>${e(r.trigger)}</td><td>${e(r.symptom)}</td><td>${e(r.rootCause)}</td><td>${e(r.expected)}</td><td>${r.scenario ? `<a href="#s-${e(r.scenario)}">${e(r.scenario)}</a>` : ''}</td></tr>`).join('')}</tbody></table></div>`
  : `<p class="empty">${T("No bug was fixed during this work.")}</p>`}
</main></div>
<dialog id="viewer" class="viewer" aria-label="${T("Screenshot")}">
  <header><div class="where" aria-live="polite"><b></b><span></span></div><span class="result"></span><span class="count"></span><button type="button" class="close" aria-label="${T("Close")}" title="${T("Close")}"><svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m4 4 8 8M12 4l-8 8"/></svg></button></header>
  <div class="stage"><button type="button" class="prev" aria-label="${T("Previous screenshot")}" title="${T("Previous screenshot")}"><svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 3 5 8l5 5"/></svg></button><img alt=""><button type="button" class="next" autofocus aria-label="${T("Next screenshot")}" title="${T("Next screenshot")}"><svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 3 5 5-5 5"/></svg></button></div>
  <dl><div><dt>${T("Expected")}</dt><dd class="expected"></dd></div><div><dt>${T("Actual")}</dt><dd class="actual"></dd></div></dl>
</dialog>
<script>
document.querySelectorAll('.scenario').forEach((sc) => {
  const video = sc.querySelector('video'); if (!video) return; const buttons = [...sc.querySelectorAll('.chapters button')];
  buttons.forEach((b) => b.addEventListener('click', () => {
    const seek = () => { video.currentTime = Math.min(Number(b.dataset.seek), video.duration || Infinity); video.play().catch(() => {}); };
    if (video.readyState >= 1) seek(); else { video.addEventListener('loadedmetadata', seek, { once: true }); video.load(); }
  }));
  video.addEventListener('timeupdate', () => {
    const current = buttons.findLast((b) => Number(b.dataset.seek) <= video.currentTime);
    buttons.forEach((b) => b.classList.toggle('now', b === current));
  });
});
document.querySelectorAll('.filters button').forEach((btn) => btn.addEventListener('click', () => {
  document.querySelectorAll('.filters button').forEach((b) => b.setAttribute('aria-pressed', String(b === btn)));
  const f = btn.dataset.filter;
  document.querySelectorAll('.scenario').forEach((sc) => { sc.hidden = !(f === 'all' || (f === 'failed' ? sc.dataset.failed === 'true' : sc.dataset.type === f)); });
}));
const viewer = document.getElementById('viewer');
const part = (selector) => viewer.querySelector(selector);
let current = null;
// Scenarios hidden by the filter are left out of prev and next.
const shownThumbs = () => [...document.querySelectorAll('.scenario:not([hidden]) .thumb')];
const show = (thumb) => {
  const thumbs = shownThumbs(), index = thumbs.indexOf(thumb), cells = thumb.closest('tr').cells, img = thumb.querySelector('img');
  current = thumb;
  part('.stage img').src = img.src; part('.stage img').alt = img.alt;
  part('.where b').textContent = img.alt;
  part('.where span').textContent = thumb.closest('.scenario').querySelector('h3').textContent;
  part('.result').innerHTML = cells[4].innerHTML;
  part('.expected').textContent = cells[2].textContent; part('.actual').textContent = cells[3].textContent;
  part('.count').textContent = (index + 1) + ' / ' + thumbs.length;
  part('.prev').disabled = index <= 0; part('.next').disabled = index >= thumbs.length - 1;
  if (!viewer.open) viewer.showModal();
};
const move = (offset) => { const thumbs = shownThumbs(), target = thumbs[thumbs.indexOf(current) + offset]; if (target) show(target); };
document.querySelectorAll('.thumb').forEach((thumb) => thumb.addEventListener('click', () => show(thumb)));
part('.prev').addEventListener('click', () => move(-1));
part('.next').addEventListener('click', () => move(1));
// Anything except the arrows and the result text closes the viewer.
viewer.addEventListener('click', (event) => { if (!event.target.closest('.prev, .next, dl')) viewer.close(); });
viewer.addEventListener('close', () => current.focus());
// On document: a focused arrow that becomes disabled drops focus out of the viewer.
document.addEventListener('keydown', (event) => {
  if (!viewer.open) return;
  if (event.key === 'ArrowLeft') move(-1);
  if (event.key === 'ArrowRight') move(1);
});
</script></body></html>`;

writeFileSync(join(out, 'index.html'), html);
console.log(`Wrote ${join(out, 'index.html')}: ${scenarios.length} scenarios, ${total.pass} passed, ${total.fail} failed, ${total.skip} skipped, ${coverage.filter((c) => c.status === 'gap').length} AC without a scenario.`);
