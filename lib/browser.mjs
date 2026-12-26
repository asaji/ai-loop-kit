// lib/browser.mjs — browser tests for code projects. Opens the app in a real
// headless Chrome, runs basic checks at desktop and phone size, then the
// app's own tests in browser-tests/*.test.mjs. Needs Node 20+ and Chrome,
// no packages: it talks to Chrome over --remote-debugging-pipe.
//
// node browser.mjs --root <app copy> --page <file or http://localhost:PORT/...>
//                  --out <screenshot folder> [--serve "<command>"] [--name PREFIX]
// node browser.mjs --find      prints the Chrome it would use
// Exit: 0 all passed, 1 something failed (or couldn't run: never a silent skip).
import { spawn, spawnSync } from 'node:child_process';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const arg = (name, dflt = '') => {
  const i = process.argv.indexOf('--' + name);
  return i > 0 ? process.argv[i + 1] ?? dflt : dflt;
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const WAIT = 5000;           // how long page.* helpers wait for something
const TEST_LIMIT = 30000;    // one test, at most

function findChrome() {
  if (process.env.CHROME_BIN) return fs.existsSync(process.env.CHROME_BIN) ? process.env.CHROME_BIN : '';
  const mac = ['Google Chrome', 'Chromium', 'Microsoft Edge', 'Brave Browser'].flatMap((n) =>
    ['/Applications', os.homedir() + '/Applications'].map((d) => `${d}/${n}.app/Contents/MacOS/${n}`));
  for (const f of mac) if (fs.existsSync(f)) return f;
  for (const n of ['google-chrome', 'google-chrome-stable', 'chromium', 'chromium-browser', 'microsoft-edge']) {
    const r = spawnSync('sh', ['-c', `command -v ${n}`], { encoding: 'utf8' });
    if (r.status === 0) return r.stdout.trim();
  }
  return '';
}

if (process.argv.includes('--find')) {
  const c = findChrome();
  if (c) console.log(c);
  process.exit(c ? 0 : 1);
}

// ---- Chrome ----

class Chrome {
  constructor(bin) {
    this.dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ailoop-chrome-'));
    this.proc = spawn(bin, ['--headless=new', '--remote-debugging-pipe', `--user-data-dir=${this.dir}`,
      '--no-first-run', '--no-default-browser-check', '--disable-extensions', '--disable-background-networking',
      '--disable-component-update', '--disable-sync', '--use-mock-keychain', '--password-store=basic',
      '--mute-audio', '--force-color-profile=srgb', 'about:blank'],
    { stdio: ['ignore', 'ignore', 'ignore', 'pipe', 'pipe'] });
    this.id = 0; this.calls = new Map(); this.sessions = new Map(); this.closed = false;
    const dead = () => {
      this.closed = true;
      for (const c of this.calls.values()) c.reject(new Error('Chrome stopped unexpectedly'));
      this.calls.clear();
    };
    this.proc.on('exit', dead); this.proc.on('error', dead);
    this.proc.stdio[3].on('error', () => {});
    let buf = [];
    this.proc.stdio[4].on('data', (d) => {
      let i;
      while ((i = d.indexOf(0)) >= 0) {
        buf.push(d.subarray(0, i)); d = d.subarray(i + 1);
        this.receive(JSON.parse(Buffer.concat(buf).toString('utf8'))); buf = [];
      }
      if (d.length) buf.push(d);
    });
  }
  receive(m) {
    if (m.id) {
      const c = this.calls.get(m.id); this.calls.delete(m.id);
      if (c) m.error ? c.reject(new Error(`${c.method}: ${m.error.message}`)) : c.resolve(m.result);
    } else this.sessions.get(m.sessionId)?.(m.method, m.params);
  }
  send(method, params = {}, sessionId) {
    if (this.closed) return Promise.reject(new Error('Chrome is not running'));
    const id = ++this.id;
    return new Promise((resolve, reject) => {
      this.calls.set(id, { resolve, reject, method });
      this.proc.stdio[3].write(JSON.stringify({ id, method, params, sessionId }) + '\0');
    });
  }
  async stop() {
    if (!this.closed) {
      this.send('Browser.close').catch(() => {});
      for (let i = 0; i < 40 && !this.closed; i++) await sleep(50);
    }
    this.kill();
  }
  kill() {
    if (!this.closed) this.proc.kill('SIGKILL');
    try { fs.rmSync(this.dir, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 }); } catch { /* left in the temp folder */ }
  }
}

// ---- one page, in its own clean browser profile ----

const KEYS = { Enter: 13, Tab: 9, Escape: 27, Backspace: 8, Delete: 46, ' ': 32,
  ArrowLeft: 37, ArrowUp: 38, ArrowRight: 39, ArrowDown: 40, Home: 36, End: 35, PageUp: 33, PageDown: 34 };

// Runs in the page. Selectors are CSS, or "text=Save" for the innermost
// visible element with that text.
function locate(sel) {
  const shown = (e) => { const r = e.getBoundingClientRect(); const s = getComputedStyle(e);
    return r.width > 0 && r.height > 0 && s.visibility !== 'hidden'; };
  if (!sel.startsWith('text=')) { const all = [...document.querySelectorAll(sel)]; return all.find(shown) || all[0] || null; }
  const want = sel.slice(5).trim();
  const hits = [...document.querySelectorAll('body *')].filter((e) => shown(e) && (e.innerText ?? '').trim() === want);
  return hits.find((e) => !hits.some((h) => h !== e && e.contains(h))) || null;
}

class Page {
  static async create(chrome, base, outDir, prefix, ignore) {
    const p = new Page();
    Object.assign(p, { chrome, base, outDir, prefix, ignore, errors: [], requests: [], inflight: new Map(), urls: new Map(), quietAt: Date.now(), loads: 0, allowed: [] });
    p.context = (await chrome.send('Target.createBrowserContext')).browserContextId;
    p.target = (await chrome.send('Target.createTarget', { url: 'about:blank', browserContextId: p.context })).targetId;
    p.session = (await chrome.send('Target.attachToTarget', { targetId: p.target, flatten: true })).sessionId;
    chrome.sessions.set(p.session, (m, x) => p.event(m, x));
    for (const d of ['Page', 'Runtime', 'Network', 'Log', 'DOM']) await p.cdp(`${d}.enable`);
    await p.resize(1280, 800);
    return p;
  }
  cdp(method, params) { return this.chrome.send(method, params, this.session); }
  event(m, x) {
    if (m === 'Page.loadEventFired') this.loads++;
    else if (m === 'Page.frameNavigated' && !x.frame.parentId) {
      // Chrome doesn't always report the end of requests the previous page left behind.
      for (const [id, loader] of this.inflight) if (loader !== x.frame.loaderId) this.inflight.delete(id);
    }
    else if (m === 'Page.javascriptDialogOpening') this.cdp('Page.handleJavaScriptDialog', { accept: true }).catch(() => {});
    else if (m === 'Runtime.exceptionThrown') {
      const d = x.exceptionDetails; this.problem('Uncaught error: ' + (d.exception?.description || d.text));
    } else if (m === 'Runtime.consoleAPICalled' && (x.type === 'error' || x.type === 'assert')) {
      this.problem('console.error: ' + x.args.map((a) => a.value ?? a.description ?? a.type).join(' '));
    } else if (m === 'Log.entryAdded' && x.entry.level === 'error' && x.entry.source !== 'network') {
      this.problem(`${x.entry.source}: ${x.entry.text}`);
    } else if (m === 'Network.requestWillBeSent') {
      this.urls.set(x.requestId, x.request.url);
      if (!/^(data|blob|about):/.test(x.request.url)) this.requests.push(x.request.url);
      if (x.type !== 'EventSource') this.inflight.set(x.requestId, x.loaderId);
    } else if (m === 'Network.responseReceived' && x.response.status >= 400) {
      this.problem(`HTTP ${x.response.status}: ${x.response.url}`);
    } else if (m === 'Network.loadingFinished' || m === 'Network.loadingFailed') {
      this.inflight.delete(x.requestId); this.quietAt = Date.now();
      if (m === 'Network.loadingFailed' && !x.canceled) this.problem(`Failed to load (${x.blockedReason || x.errorText}): ${this.urls.get(x.requestId)}`);
    }
  }
  problem(t) {
    if (/\/favicon\.ico$/.test(t)) return;   // browsers ask for it by themselves
    t = t.slice(0, 600);
    if (![...this.ignore, ...this.allowed].some((a) => (a instanceof RegExp ? a.test(t) : t.includes(a)))) this.errors.push(t);
  }
  /** Don't fail this test for errors that match (text or RegExp). */
  allowErrors(m) { this.allowed.push(m); this.errors = this.errors.filter((t) => !(m instanceof RegExp ? m.test(t) : t.includes(m))); }

  /** Opens the app's page, or another one relative to it. */
  async open(rel = '') {
    const before = this.loads;
    const r = await this.cdp('Page.navigate', { url: new URL(rel, this.base).href });
    if (r.errorText) throw new Error(`Couldn't open ${new URL(rel, this.base).href}: ${r.errorText}`);
    if (r.loaderId) await this.loaded(before);
  }
  async reload() { const before = this.loads; await this.cdp('Page.reload'); await this.loaded(before); }
  async loaded(before) {
    const end = Date.now() + 15000;
    while (this.loads === before) { if (Date.now() > end) throw new Error('The page did not finish loading in 15 s'); await sleep(20); }
    await this.settle();
  }
  /** Waits until nothing has loaded for a moment (at most 5 s). */
  async settle() {
    const end = Date.now() + WAIT;
    while (Date.now() < end && (this.inflight.size || Date.now() - this.quietAt < 250)) await sleep(25);
  }
  /** Runs a function in the page and returns its (JSON) result. */
  async eval(fn, ...args) {
    const expression = typeof fn === 'function' ? `(${fn})(...${JSON.stringify(args)})` : String(fn);
    const r = await this.cdp('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true, userGesture: true });
    if (r.exceptionDetails) throw new Error('In the page: ' + (r.exceptionDetails.exception?.description || r.exceptionDetails.text));
    return r.result.value;
  }
  /** Waits until fn returns something truthy in the page, and returns it. */
  async waitFor(fn, ...args) {
    const end = Date.now() + WAIT; let last;
    for (;;) {
      try { const v = await this.eval(fn, ...args); if (v) return v; last = ''; } catch (e) { last = ` (${e.message.split('\n')[0]})`; }
      if (Date.now() > end) throw new Error(`Waited ${WAIT / 1000} s for: ${String(fn).slice(0, 200)}${args.length ? ' with ' + JSON.stringify(args) : ''}${last}`);
      await sleep(50);
    }
  }
  async point(sel) {
    const at = `(sel) => { const e = (${locate})(sel); if (!e) return { why: 'not found' };
      e.scrollIntoView({ block: 'center', inline: 'center', behavior: 'instant' }); const r = e.getBoundingClientRect();
      if (!r.width || !r.height) return { why: 'not visible' }; if (e.disabled) return { why: 'disabled' };
      const x = r.x + r.width / 2, y = r.y + r.height / 2, top = document.elementFromPoint(x, y);
      if (!top || !(e.contains(top) || top.contains(e) || top.closest('label')?.control === e || e.shadowRoot)) return { why: 'covered by <' + (top ? top.tagName.toLowerCase() + (top.id ? ' id=' + top.id : '') : 'nothing') + '>' };
      return { x, y }; }`;
    const end = Date.now() + WAIT;
    for (;;) {
      const p = await this.eval(`(${at})(${JSON.stringify(sel)})`);
      if (!p.why) return p;
      if (Date.now() > end) throw new Error(`${sel}: ${p.why}`);
      await sleep(50);
    }
  }
  mouse(type, p, extra = {}) { return this.cdp('Input.dispatchMouseEvent', { type, x: p.x, y: p.y, ...extra }); }
  /** Real mouse click. Waits until the element is visible, enabled and not covered. */
  async click(sel) {
    const p = await this.point(sel);
    await this.mouse('mouseMoved', p);
    await this.mouse('mousePressed', p, { button: 'left', clickCount: 1 });
    await this.mouse('mouseReleased', p, { button: 'left', clickCount: 1 });
    await this.settle();
  }
  async hover(sel) { await this.mouse('mouseMoved', await this.point(sel)); }
  /** Replaces a field's contents by typing. */
  async fill(sel, text) {
    await this.point(sel);
    await this.eval(`(() => { const e = (${locate})(${JSON.stringify(sel)}); e.focus(); e.select?.(); })()`);
    const kind = await this.eval(`(${locate})(${JSON.stringify(sel)}).type`);
    if (['date', 'time', 'month', 'week', 'datetime-local', 'color', 'range'].includes(kind)) {
      await this.eval(`(() => { const e = (${locate})(${JSON.stringify(sel)}); Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(e, ${JSON.stringify(text)});
        for (const t of ['input', 'change']) e.dispatchEvent(new Event(t, { bubbles: true })); })()`);
    } else if (text === '') await this.press('Backspace');
    else await this.cdp('Input.insertText', { text });
    await this.settle();
  }
  /** Chooses an option of a <select>, by value or label. */
  async select(sel, want) {
    await this.point(sel);
    const ok = await this.eval(`(() => { const e = (${locate})(${JSON.stringify(sel)}); const w = ${JSON.stringify(want)};
      const o = [...e.options].find((x) => x.value === w || x.label === w); if (!o) return false; e.value = o.value;
      for (const t of ['input', 'change']) e.dispatchEvent(new Event(t, { bubbles: true })); return true; })()`);
    if (!ok) throw new Error(`${sel} has no option "${want}"`);
    await this.settle();
  }
  /** Presses a key: "Tab", "Shift+Tab", "Enter", "ArrowDown", "a", ... */
  async press(combo) {
    const parts = combo === '+' ? ['+'] : combo.split('+'); const key = parts.pop() === 'Space' ? ' ' : combo.split('+').pop() || '+';
    const modifiers = parts.reduce((n, m) => n | ({ Alt: 1, Control: 2, Meta: 4, Shift: 8 }[m] || 0), 0);
    const k = { key, modifiers, windowsVirtualKeyCode: KEYS[key] || key.toUpperCase().charCodeAt(0), code: key === ' ' ? 'Space' : key.length > 1 ? key : undefined };
    const text = key === 'Enter' ? '\r' : key.length === 1 && !(modifiers & 7) ? key : undefined;
    await this.cdp('Input.dispatchKeyEvent', { type: text ? 'keyDown' : 'rawKeyDown', ...k, text });
    await this.cdp('Input.dispatchKeyEvent', { type: 'keyUp', ...k });
    await this.settle();
  }
  /** Puts files (absolute paths) into an <input type=file>. */
  async setFiles(sel, files) {
    const { result } = await this.cdp('Runtime.evaluate', { expression: `document.querySelector(${JSON.stringify(sel)})` });
    if (!result.objectId) throw new Error(`${sel}: not found`);
    await this.cdp('DOM.setFileInputFiles', { objectId: result.objectId, files: [].concat(files) });
    await this.settle();
  }
  /** The visible text of an element. */
  text(sel) { return this.eval(`(${locate})(${JSON.stringify(sel)})?.innerText ?? null`); }
  /** How many elements match a CSS selector. */
  count(sel) { return this.eval((s) => document.querySelectorAll(s).length, sel); }
  /** Position and size: { x, y, width, height }. */
  box(sel) { return this.eval(`(() => { const r = (${locate})(${JSON.stringify(sel)})?.getBoundingClientRect(); return r ? { x: r.x, y: r.y, width: r.width, height: r.height } : null; })()`); }
  /** Waits until an element's text contains a string or matches a RegExp. */
  async expectText(sel, want) {
    const end = Date.now() + WAIT; let got;
    do {
      got = await this.text(sel);
      if (got !== null && (want instanceof RegExp ? want.test(got) : got.includes(want))) return;
      await sleep(50);
    } while (Date.now() < end);
    throw new Error(`${sel}: expected text ${want instanceof RegExp ? want : JSON.stringify(want)}, found ${got === null ? 'no such element' : JSON.stringify(got.slice(0, 300))}`);
  }
  async resize(width, height, mobile = false) {
    await this.cdp('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: mobile ? 2 : 1, mobile });
  }
  async screenshot(name) {
    const { data } = await this.cdp('Page.captureScreenshot', { format: 'png' });
    const f = path.join(this.outDir, `${this.prefix}${name.replace(/[^a-zA-Z0-9_-]+/g, '-').slice(0, 60)}.png`);
    fs.writeFileSync(f, Buffer.from(data, 'base64'));
    return f;
  }
  async close() {
    this.chrome.sessions.delete(this.session);
    await this.chrome.send('Target.disposeBrowserContext', { browserContextId: this.context }).catch(() => {});
  }
}

// ---- the app's own server ----

// Problems with this machine or the settings, not the app: exit code 2, so
// the loop doesn't ask the builder to fix them.
class SetupError extends Error {}

const answers = async (url) => { try { await fetch(url, { signal: AbortSignal.timeout(2000), redirect: 'manual' }); return true; } catch { return false; } };

async function startServer(cmd, url, root) {
  if (await answers(url)) throw new SetupError(`Something is already running at ${url}, so the test would open that instead of the loop's copy. Stop it, or use another port for the tests.`);
  let log = '';
  const proc = spawn('bash', ['-c', cmd], { cwd: root, detached: true, stdio: ['ignore', 'pipe', 'pipe'], env: { ...process.env, CI: '1' } });
  let done = false;
  proc.on('exit', () => { done = true; }); proc.on('error', () => { done = true; });
  for (const s of [proc.stdout, proc.stderr]) s.on('data', (d) => { log = (log + d).slice(-2000); });
  const kill = (sig) => { try { process.kill(-proc.pid, sig); } catch { /* already gone */ } };
  const server = { kill, async stop() { kill('SIGTERM'); for (let i = 0; i < 40 && !done; i++) await sleep(50); kill('SIGKILL'); } };
  cleanups.push(() => kill('SIGKILL'));
  const end = Date.now() + 60000;
  while (!(await answers(url))) {
    if (done || Date.now() > end) { await server.stop(); throw new Error(`The app's server ${done ? 'stopped' : 'did not answer at ' + url + ' within 60 s'}. Its last output:\n${log}`); }
    await sleep(200);
  }
  return server;
}

// ---- run ----

const cleanups = [];
for (const s of ['SIGINT', 'SIGTERM', 'SIGHUP', 'SIGALRM']) {
  process.on(s, () => {
    console.log(s === 'SIGALRM' ? 'Stopped: the time limit (CHECK_TIMEOUT_SEC) was reached.' : 'Stopped.');
    for (const c of cleanups) c();
    process.exit(1);
  });
}

let failed = 0, passed = 0, setup = false;
async function step(name, fn, limit = TEST_LIMIT) {
  const t0 = Date.now(); let timer;
  try {
    await Promise.race([fn(), new Promise((_, no) => { timer = setTimeout(() => no(new Error(`took longer than ${limit / 1000} s`)), limit); })]);
    passed++; console.log(`ok      ${name} (${((Date.now() - t0) / 1000).toFixed(1)} s)`);
  } catch (e) {
    failed++; console.log(`FAILED  ${name}`);
    const where = /browser-tests\/[^\s)]+/.exec(e.stack || '')?.[0];
    console.log(String(e.message || e).split('\n').slice(0, 12).map((l) => '        ' + l).join('\n') + (where ? `\n        at ${where}` : ''));
  } finally { clearTimeout(timer); }
}

async function main() {
  const root = fs.realpathSync(arg('root')); const pageArg = arg('page'); const out = path.resolve(arg('out'));
  const prefix = arg('name') ? arg('name') + '-' : ''; const serve = arg('serve');
  fs.mkdirSync(out, { recursive: true });
  const bin = findChrome();
  if (!bin) throw new SetupError('Chrome was not found. Install Google Chrome, or set its path: loop config CHROME_BIN="/path/to/chrome"');
  const http = /^https?:/.test(pageArg);
  let base = pageArg;
  if (http && !serve) throw new SetupError('BROWSER_SERVE is not set: the command that starts the app on that port.');
  if (!http) {
    const f = path.join(root, pageArg);
    if (!fs.existsSync(f)) throw new Error(`BROWSER_PAGE doesn't exist in the app: ${pageArg}`);
    base = pathToFileURL(f).href;
  }
  const dir = path.join(root, 'browser-tests');
  const ignoreFile = path.join(dir, 'ignore.txt');
  const ignore = fs.existsSync(ignoreFile) ? fs.readFileSync(ignoreFile, 'utf8').split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('#')) : [];
  const server = serve ? await startServer(serve, base, root) : null;
  const chrome = new Chrome(bin);
  cleanups.push(() => chrome.kill());
  const hosts = new Set(); const shots = [];
  const withPage = async (fn, label) => {
    const page = await Page.create(chrome, base, out, prefix, ignore);
    try {
      await fn(page);
      if (page.errors.length) throw new Error([...new Set(page.errors)].slice(0, 6).join('\n'));
    } catch (e) {
      if (label) try { e.message += `\nScreenshot: ${await page.screenshot('failed-' + label)}`; } catch { /* the page is gone */ }
      throw e;
    } finally {
      for (const u of page.requests) { const h = new URL(u); if (/^(https?|wss?):$/.test(h.protocol) && !['localhost', '127.0.0.1'].includes(h.hostname)) hosts.add(h.hostname); }
      await page.close();
    }
  };
  try {
    console.log(`Page: ${pageArg}   Browser: ${(await chrome.send('Browser.getVersion')).product}`);
    await chrome.send('Browser.setDownloadBehavior', { behavior: 'deny' });
    let sideways = false;
    for (const [name, w, h, mobile] of [['desktop', 1280, 800, false], ['phone', 390, 844, true]]) {
      await step(`opens without errors, ${name} size`, () => withPage(async (page) => {
        await page.resize(w, h, mobile);
        await page.open();
        shots.push(await page.screenshot(name));
        const empty = await page.eval(() => !document.body || (!document.body.innerText.trim() && !document.querySelector('img,svg,canvas,video,input,button')));
        if (empty) throw new Error('The page is blank');
        if (mobile) sideways = await page.eval(() => document.documentElement.scrollWidth > window.innerWidth + 1);
      }));
    }
    const files = fs.existsSync(dir) ? fs.readdirSync(dir).filter((f) => f.endsWith('.test.mjs')).sort() : [];
    for (const f of files) {
      const tests = [];
      try {
        const mod = await import(pathToFileURL(path.join(dir, f)).href);
        if (typeof mod.default !== 'function') throw new Error('it must export default ({ test }) => { ... }');
        await mod.default({ test: (name, fn) => tests.push([name, fn]) });
        if (!tests.length) throw new Error('it has no tests');
      } catch (e) { await step(`load browser-tests/${f}`, () => { throw e; }); continue; }
      for (const [name, fn] of tests) await step(`${f}: ${name}`, () => withPage((page) => fn({ page, assert, root }), name));
    }
    if (!files.length) console.log('note    The app has no tests in browser-tests/ yet; only the basic checks ran.');
    if (sideways) console.log('note    At phone size the page is wider than the screen, so it scrolls sideways.');
    if (hosts.size) console.log(`note    The page contacted: ${[...hosts].sort().join(', ')}`);
    if (ignore.length) console.log(`note    Errors ignored by browser-tests/ignore.txt: ${ignore.join(' | ')}`);
    if (shots.length) console.log(`Screenshots: ${shots.join('  ')}`);
  } finally {
    await chrome.stop();
    await server?.stop();
  }
}

try { await main(); } catch (e) { failed++; setup = e instanceof SetupError; console.log(`FAILED  ${e.message}`); }
console.log(`${passed} passed, ${failed} failed`);
process.exit(setup ? 2 : failed ? 1 : 0);
