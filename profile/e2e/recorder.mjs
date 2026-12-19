// E2E recorder: one run of a scenario produces a video, a screenshot per step, and a results file.
// Usage and API: README.md in this folder. Credentials must be read by the scenario at run time and never logged.
import { chromium } from 'playwright';
import { mkdirSync, writeFileSync, copyFileSync, rmSync } from 'node:fs';
import { join, resolve } from 'node:path';

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

class Stop extends Error {}

// Injected into every page: caption bar, cursor dot. Both survive navigation through sessionStorage.
function overlay() {
  const ensure = () => {
    const root = document.documentElement;
    if (!root) return;
    let cap = document.getElementById('__e2e_cap');
    if (!cap) {
      cap = document.createElement('div');
      cap.id = '__e2e_cap';
      cap.style.cssText = 'position:fixed;top:0;left:0;right:0;z-index:2147483647;pointer-events:none;background:rgba(15,23,42,.93);color:#fff;font:600 16px/1.2 system-ui,sans-serif;padding:9px 20px;text-align:center';
      root.appendChild(cap);
    }
    cap.textContent = sessionStorage.getItem('__e2e_cap') || '';
    cap.style.display = cap.textContent ? 'block' : 'none';
    if (!document.getElementById('__e2e_dot')) {
      const dot = document.createElement('div');
      dot.id = '__e2e_dot';
      dot.style.cssText = 'position:fixed;width:18px;height:18px;border-radius:50%;background:rgba(239,68,68,.75);border:2px solid #fff;box-shadow:0 0 6px rgba(0,0,0,.5);z-index:2147483647;pointer-events:none;display:none;transform:translate(-50%,-50%)';
      root.appendChild(dot);
    }
  };
  window.__e2eCap = (text) => { sessionStorage.setItem('__e2e_cap', text); ensure(); };
  setInterval(ensure, 250);
  window.addEventListener('mousemove', (e) => {
    ensure();
    const dot = document.getElementById('__e2e_dot');
    dot.style.display = 'block'; dot.style.left = e.clientX + 'px'; dot.style.top = e.clientY + 'px';
  }, true);
}

/**
 * spec: { id, slug, title, type: 'positive'|'negative'|'edge', out, baseURL?, viewport?, slowMo?, channel?, headless? }
 * body: async (S) => { await S.step(...) }
 */
export async function runScenario(spec, body) {
  const out = resolve(spec.out);
  const media = join(out, 'media');
  const raw = join(out, 'scripts', '.raw-video');
  mkdirSync(media, { recursive: true });
  mkdirSync(join(out, 'results'), { recursive: true });
  const viewport = spec.viewport ?? { width: 1440, height: 900 };
  const name = `${spec.id}-${spec.slug}`;

  // channel 'chrome' uses the installed Google Chrome, so no browser download is needed.
  const browser = await chromium.launch({ channel: spec.channel ?? 'chrome', headless: spec.headless ?? true, slowMo: spec.slowMo ?? 200 });
  const ctx = await browser.newContext({ viewport, baseURL: spec.baseURL, recordVideo: { dir: raw, size: viewport } });
  await ctx.addInitScript(overlay);
  const page = await ctx.newPage();
  page.setDefaultTimeout(spec.timeout ?? 20000);
  const video = page.video();
  const t0 = Date.now();
  const now = () => +((Date.now() - t0) / 1000).toFixed(1);

  const steps = [];
  const problems = [];
  let allowed = []; // HTTP statuses the current step expects (negative cases)
  let n = 0;
  let stopped = false;
  page.on('console', (m) => {
    // Failed requests are tracked from the response below, with their status and URL.
    if (m.type() === 'error' && !m.text().startsWith('Failed to load resource')) problems.push({ step: n, kind: 'console', text: m.text().slice(0, 200) });
  });
  page.on('pageerror', (e) => problems.push({ step: n, kind: 'pageerror', text: String(e.message).slice(0, 200) }));
  page.on('response', (r) => {
    if (r.status() >= 400 && !allowed.includes(r.status())) problems.push({ step: n, kind: 'http', text: `${r.status()} ${r.request().method()} ${r.url().replace(/^https?:\/\/[^/]+/, '').slice(0, 160)}` });
  });

  const hide = (v) => page.evaluate((vis) => {
    for (const id of ['__e2e_cap', '__e2e_dot']) { const el = document.getElementById(id); if (el) el.style.visibility = vis; }
  }, v).catch(() => {});

  const S = {
    page, ctx, sleep,
    /** Show a caption in the video without recording a step. */
    caption: (text) => page.evaluate((t) => window.__e2eCap?.(t), text).catch(() => {}),
    /** Visible action: move the cursor to the element, outline it, then click / fill / type / select. */
    async act(locator, kind = 'click', value) {
      await locator.waitFor({ state: 'visible' });
      await locator.scrollIntoViewIfNeeded();
      await locator.evaluate((el) => { el.__e2eOutline = el.style.outline; el.style.outline = '3px solid #ef4444'; el.style.outlineOffset = '2px'; });
      const box = await locator.boundingBox();
      if (box) await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2, { steps: 12 });
      await sleep(500);
      if (kind === 'click') await locator.click();
      else if (kind === 'fill') await locator.fill(String(value));
      else if (kind === 'type') { await locator.click(); await locator.pressSequentially(String(value), { delay: 50 }); }
      else if (kind === 'select') await locator.selectOption(value);
      else if (kind === 'check') await locator.check();
      else throw new Error(`unknown action kind: ${kind}`);
      await locator.evaluate((el) => { el.style.outline = el.__e2eOutline ?? ''; }).catch(() => {});
    },
    /** Poll until fn returns a truthy value. */
    async until(fn, what, ms = 15000) {
      const end = Date.now() + ms;
      let last;
      while (Date.now() < end) { try { const v = await fn(); if (v) return v; } catch (e) { last = e; } await sleep(250); }
      throw new Error(`Timed out waiting for: ${what}${last ? ` (${String(last.message).split('\n')[0]})` : ''}`);
    },
    /**
     * One audited step. fn returns the "actual" text; throwing marks the step as failed.
     * opts: { expected, ac: ['TASK-1#AC2'], expectStatus: [422], verifiedBy: 'UI'|'API'|'DB query'|..., soft: false }
     */
    async step(title, opts, fn) {
      if (stopped) return;
      n += 1;
      const rec = { n, title, expected: opts.expected ?? '', actual: '', pass: false, t: now(), ac: opts.ac ?? [], verifiedBy: opts.verifiedBy ?? 'UI', screenshot: null };
      allowed = opts.expectStatus ?? [];
      await S.caption(`${n}. ${title}`);
      try { rec.actual = String((await fn()) ?? ''); rec.pass = true; }
      catch (e) { rec.actual = String(e.message).split('\n')[0]; rec.pass = false; }
      await sleep(1200);
      const shot = `${name}-s${String(n).padStart(2, '0')}.jpg`;
      await hide('hidden');
      await page.screenshot({ path: join(media, shot), type: 'jpeg', quality: 78 }).then(() => { rec.screenshot = `media/${shot}`; }).catch(() => {});
      await hide('');
      allowed = [];
      steps.push(rec);
      console.log(`${rec.pass ? 'PASS' : 'FAIL'} ${spec.id} #${n} ${title} :: ${rec.actual.slice(0, 140)}`);
      await sleep(800);
      if (!rec.pass && !opts.soft) { stopped = true; throw new Stop(title); }
    },
    /** Record a step that could not be run, with the reason. It counts as skipped, never as passed. */
    skip(title, opts, reason) {
      n += 1;
      steps.push({ n, title, expected: opts.expected ?? '', actual: reason, pass: null, t: now(), ac: opts.ac ?? [], verifiedBy: '-', screenshot: null });
      console.log(`SKIP ${spec.id} #${n} ${title}`);
    },
  };

  let fatal = null;
  try { await body(S); }
  catch (e) { if (!(e instanceof Stop)) { fatal = String(e.message).split('\n')[0]; console.log('SCENARIO ERROR:', fatal); } }
  const duration = now();
  await page.close(); await ctx.close(); await browser.close();
  copyFileSync(await video.path(), join(media, `${name}.webm`));
  rmSync(raw, { recursive: true, force: true });

  const result = { id: spec.id, slug: spec.slug, title: spec.title, type: spec.type ?? 'positive', duration, video: `media/${name}.webm`, viewport, steps, problems, fatal, recordedAt: new Date().toISOString() };
  writeFileSync(join(out, 'results', `${name}.json`), JSON.stringify(result, null, 2));
  const count = (v) => steps.filter((s) => s.pass === v).length;
  if (fatal || count(false)) process.exitCode = 1; // lets a kept scenario file fail a CI run
  console.log(`DONE ${spec.id} pass=${count(true)} fail=${count(false)} skip=${count(null)} duration=${duration}s problems=${problems.length}`);
  return result;
}
