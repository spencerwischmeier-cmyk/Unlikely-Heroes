#!/usr/bin/env node
// Browser memory test for the web build (phones: iPhone Safari reloads the page when it gets too big).
//
//   node web/memtest.js                      serve ./site (from web/build.sh) and measure a phone run
//   node web/memtest.js --site=DIR --secs=900 --args=--mem-log,--auto-new
//   node web/memtest.js --url=http://host/   measure a site that is already served
//   node web/memtest.js --drop=20000000      cut the first download of each game part after 20 MB
//                                            (checks the loader's retry / Range resume in shell.html;
//                                            add --no-range for a server that ignores Range: the part restarts)
//   node web/memtest.js --intro-at=REGEX     builds without the "[mem] New Game pressed" line: this line starts "intro"
//   node web/memtest.js --boot-only          stop once the PLAY button shows (loader + JS memory only)
//   node web/memtest.js --fine               the heap grows by exactly what malloc needs (not ~20% at a time), so every
//                                            growth is a new high-water mark: shows who pushes the peak, and the
//                                            summary's peak "need" per phase is the real figure to keep under a step
//   node web/memtest.js --sw                 service worker on: boot, tap PLAY (installs it), then reload and
//                                            boot again while the worker caches the parts (phase "reload")
//
// Opens index.html?quality=phone&touch=1&args=... in headless Chromium (Pixel 7 landscape, SwiftShader
// WebGL, service workers blocked), taps PLAY, and logs:
//   - every wasm heap growth (WebAssembly.Memory.grow is wrapped, so the line lands in order with the
//     game's own console lines), and the game lines just before each growth
//   - the JS heap (performance.memory, precise) and the renderer process RSS every 2 s
// Phases: boot (until PLAY), title, intro (from "[mem] New Game pressed" to "[mem] cutscene end intro"; needs --mem-log),
// gameplay. The summary prints the peaks per phase and the biggest growths.
// Booting takes ~2 min in SwiftShader and the intro several more: allow ~15 min (default --secs=900).
// Needs: node, `playwright` with Chromium (preinstalled in the cloud workers).
// (web/package.json makes .js files ES modules; createRequire keeps NODE_PATH lookups for playwright)
import { createRequire } from 'module';
import { fileURLToPath } from 'url';
const require = createRequire(import.meta.url);
const __dirname = require('path').dirname(fileURLToPath(import.meta.url));
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium, devices } = require('playwright');

const opt = { site: path.join(__dirname, '..', 'site'), secs: 900, args: '--mem-log,--auto-new', port: 0,
  quality: 'phone', after: 120, shots: '' };
for (const a of process.argv.slice(2)) {
  const m = a.match(/^--([\w-]+)(?:=(.*))?$/);
  if (!m) { console.error('bad arg ' + a); process.exit(2); }
  opt[m[1].replace(/-(\w)/g, (_, c) => c.toUpperCase())] = m[2] === undefined ? true : m[2];
}
const MB = n => Math.round(n / 1e6);
const introRe = opt.introAt ? new RegExp(opt.introAt) : null;   // --intro-at=REGEX: another line starts the intro phase (older builds)

// --- static server (Range requests like GitHub Pages, optional dropped connections) ---
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json',
  '.png': 'image/png', '.part': 'application/octet-stream' };
const dropped = new Set();
function serve(root) {
  return http.createServer((req, res) => {
    const u = new URL(req.url, 'http://x');
    const f = path.join(root, decodeURIComponent(u.pathname === '/' ? '/index.html' : u.pathname));
    if (!f.startsWith(root) || !fs.existsSync(f) || !fs.statSync(f).isFile()) { res.writeHead(404); return res.end(); }
    const size = fs.statSync(f).size;
    let start = 0, end = size - 1, code = 200;
    const r = opt.noRange ? null : /bytes=(\d+)-(\d*)/.exec(req.headers.range || '');
    if (r) { start = +r[1]; if (r[2]) end = +r[2]; code = 206; }
    const h = { 'Content-Type': TYPES[path.extname(f)] || 'application/octet-stream', 'Content-Length': end - start + 1,
      'Accept-Ranges': opt.noRange ? 'none' : 'bytes', 'Cache-Control': 'no-cache' };
    if (code === 206) h['Content-Range'] = `bytes ${start}-${end}/${size}`;
    if (opt.fine && path.basename(f) === 'index.js') {   // --fine: grow the heap only as far as malloc asks
      const src = fs.readFileSync(f, 'utf8'), OVER = 'overGrownHeapSize=oldSize*(1+.2/cutDown)';
      if (!src.includes(OVER)) log('WARNING: --fine found no heap growth formula in index.js');
      const body = Buffer.from(src.replace(OVER, 'overGrownHeapSize=requestedSize'));
      res.writeHead(200, { 'Content-Type': TYPES['.js'], 'Content-Length': body.length, 'Cache-Control': 'no-cache' });
      return res.end(body);
    }
    res.writeHead(code, h);
    const s = fs.createReadStream(f, { start, end });
    const drop = +opt.drop || 0;
    if (drop && f.endsWith('.part') && !dropped.has(f)) {   // cut this part's first download mid-way
      dropped.add(f);
      let sent = 0;
      s.on('data', c => { sent += c.length; if (sent > drop) { log('SERVER: dropping connection for ' + path.basename(f) + ' at ' + MB(sent) + ' MB'); s.destroy(); res.destroy(); } });
    }
    s.pipe(res);
    if (r || /retry=/.test(u.search) || req.headers.range) log(`SERVER: ${req.url} ${code}${r ? ' range ' + start + '-' : ''}`);
  });
}

// --- log + samples ---
const t0 = Date.now();
const ts = () => ((Date.now() - t0) / 1000).toFixed(1);
const lines = [];          // recent game console lines (for "what preceded this growth")
let fineLogged = 0;
const growths = [];        // { t, from, to, phase, before: [lines] }
const samples = [];        // { t, phase, wasm, js, rss }
let phase = 'boot';
const peaks = {};
function peak(kind, v) { if (v == null) return; const p = peaks[phase] ||= {}; p[kind] = Math.max(p[kind] || 0, v); }
function log(s) { console.log(ts().padStart(6) + 's ' + s); }
function setPhase(p) { if (p === phase) return; phase = p; log('==== phase: ' + p); }

function rendererRss() {
  try {   // Linux only: the biggest renderer process started by this node process
    const kids = {}, info = {};
    for (const pid of fs.readdirSync('/proc').filter(d => /^\d+$/.test(d))) {
      try {
        const st = fs.readFileSync(`/proc/${pid}/stat`, 'utf8');
        const ppid = st.slice(st.lastIndexOf(')') + 2).split(' ')[1];
        (kids[ppid] ||= []).push(pid);
      } catch (e) {}
    }
    let best = 0, total = 0;
    const walk = pid => {
      for (const k of kids[pid] || []) {
        try {
          const m = /VmRSS:\s+(\d+) kB/.exec(fs.readFileSync(`/proc/${k}/status`, 'utf8'));
          if (m && fs.readFileSync(`/proc/${k}/cmdline`, 'utf8').includes('--type=renderer')) best = Math.max(best, +m[1] * 1024);
          if (m) total += +m[1] * 1024;
        } catch (e) {}
        walk(k);
      }
    };
    walk(String(process.pid));
    return best ? { best, total } : null;
  } catch (e) { return null; }
}

(async () => {
  let server = null, base = opt.url;
  if (!base) {
    const root = path.resolve(opt.site);
    if (!fs.existsSync(path.join(root, 'index.html'))) { console.error('no site at ' + root + ' (run web/build.sh)'); process.exit(2); }
    server = serve(root);
    await new Promise(r => server.listen(+opt.port || 0, '127.0.0.1', r));
    base = `http://127.0.0.1:${server.address().port}/`;
  }
  if (!base.endsWith('/')) base += '/';
  const browser = await chromium.launch({ args: ['--enable-precise-memory-info', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await browser.newContext({ ...devices['Pixel 7 landscape'], serviceWorkers: opt.sw ? 'allow' : 'block' });
  await ctx.addInitScript(() => {
    const OM = WebAssembly.Memory;
    window.__mems = [];
    const keep = m => { if (m instanceof OM && !window.__mems.includes(m)) window.__mems.push(m); };
    const grab = r => { try { const inst = r.instance || r; for (const k in inst.exports) keep(inst.exports[k]); } catch (e) {} return r; };
    // emscripten's resize_heap import gets the size malloc actually needs (the heap then over-grows ~20%)
    window.__need = 0;
    const hookImports = imp => {
      try {
        for (const mod of Object.values(imp || {})) for (const k of Object.keys(mod)) {
          const f = mod[k];
          if (typeof f === 'function' && /overGrownHeapSize/.test(Function.prototype.toString.call(f))) {
            mod[k] = function (req) { window.__need = req >>> 0; return f.apply(this, arguments); };
          }
        }
      } catch (e) {}
    };
    const oi = WebAssembly.instantiate, ois = WebAssembly.instantiateStreaming;
    WebAssembly.instantiate = function (...a) { hookImports(a[1]); return oi.apply(this, a).then(grab); };
    if (ois) WebAssembly.instantiateStreaming = function (...a) { hookImports(a[1]); return ois.apply(this, a).then(grab); };
    // grow() runs inside the wasm call that needs the memory, so this line lands in order with the game's prints
    const og = OM.prototype.grow;
    OM.prototype.grow = function (pages) {
      const from = this.buffer.byteLength, r = og.call(this, pages);
      keep(this);
      console.log('[wasm] grow ' + from + ' ' + this.buffer.byteLength + ' ' + window.__need);
      return r;
    };
    // Web Audio buffers: Godot's "sample" playback decodes a whole stream into a float32 stereo AudioBuffer
    // (registration), and copies it again each time it starts playing (duplicate)
    window.__audio = { reg: 0, regBytes: 0, dup: 0, dupBytes: 0 };
    const AC = window.BaseAudioContext || window.AudioContext;
    if (AC) {
      const ocb = AC.prototype.createBuffer;
      AC.prototype.createBuffer = function (ch, len, rate) {
        const b = ocb.call(this, ch, len, rate), bytes = ch * len * 4, a = window.__audio;
        const dup = /_duplicateAudioBuffer/.test(new Error().stack || '');
        if (dup) { a.dup++; a.dupBytes += bytes; } else { a.reg++; a.regBytes += bytes; }
        const k = (dup ? 'play ' : 'registered ') + (len / rate).toFixed(2) + ' s';
        (a.by ||= {})[k] = (a.by[k] || 0) + 1;
        if (!dup && bytes > 4e6) console.log('[audio] sample registered: ' + (len / rate).toFixed(1) + ' s, ' + Math.round(bytes / 1e6) + ' MB as a Web Audio buffer');
        return b;
      };
    }
    window.__memNow = () => ({ audio: window.__audio, wasm: window.__mems.length ? Math.max(...window.__mems.map(m => m.buffer.byteLength)) : 0,
      js: performance.memory ? performance.memory.usedJSHeapSize : 0, jsTotal: performance.memory ? performance.memory.totalJSHeapSize : 0 });
  });
  const page = await ctx.newPage();
  const cdp = await ctx.newCDPSession(page).catch(() => null);
  let crashed = false, introEnd = 0, introSeen = false;
  page.on('crash', () => { crashed = true; log('PAGE CRASH (the renderer process died: out of memory here, or on a shared machine the kernel killed it)'); });
  page.on('pageerror', e => log('PAGEERR ' + e.message.slice(0, 200)));
  page.on('console', m => {
    const t = m.text();
    const g = /^\[wasm\] grow (\d+) (\d+) (\d+)/.exec(t);
    if (g) {
      const from = +g[1], to = +g[2], need = +g[3];
      growths.push({ t: ts(), from, to, need, phase, before: lines.slice(-4) });
      peak('wasm', to); peak('need', need);
      if (opt.fine) {   // many small growths: one line per 2 MB of new high-water
        if (to - fineLogged < 2e6) return;
        fineLogged = to;
      }
      log(`[wasm] heap ${MB(from)} -> ${MB(to)} MB (malloc asked for ${MB(need)} MB)`);
      return;
    }
    if (/^\s*at:|GL Driver|^WARNING: .*(GL_|glTex)/.test(t)) return;
    lines.push(ts() + 's ' + t.slice(0, 200)); if (lines.length > 50) lines.shift();
    if (!opt.quiet || /^\[mem\]|ERROR|SCRIPT/.test(t)) log('C: ' + t.slice(0, 220));
    if (/\[mem\] (New Game|Continue) pressed/.test(t) || introRe && introRe.test(t)) { introSeen = true; setPhase('intro'); }
    if (/\[mem\] cutscene end intro/.test(t)) { setPhase('gameplay'); introEnd = Date.now(); }
  });
  let busy = false, lastAudioBy = null;   // the page answers only between frames: skip ticks while one sample waits
  const sample = async () => {
    if (busy) return;
    busy = true;
    try {
      const m = await page.evaluate(() => window.__memNow());
      if (m.audio && m.audio.by) lastAudioBy = m.audio.by;
      const hu = cdp ? await cdp.send('Runtime.getHeapUsage').catch(() => null) : null;
      if (hu && hu.backingStorageSize != null) m.ab = hu.backingStorageSize;
      const rss = rendererRss();
      samples.push({ t: ts(), phase, ...m, rss });
      peak('wasm', m.wasm); peak('js', m.js); peak('ab', m.ab); if (m.audio) peak('audio', m.audio.regBytes); peak('rss', rss && rss.best); peak('all', rss && rss.total);
      log(`MEM ${phase} wasm ${MB(m.wasm)} MB  js ${MB(m.js)} MB (total ${MB(m.jsTotal)}${m.ab != null ? ', array buffers ' + MB(m.ab) : ''})` +
        (m.audio && m.audio.reg ? `  audio samples ${m.audio.reg} (${MB(m.audio.regBytes)} MB) + ${m.audio.dup} play copies (${MB(m.audio.dupBytes)} MB)` : '') + (rss ? `  renderer rss ${MB(rss.best)} MB, all chromium ${MB(rss.total)} MB` : ''));
    } catch (e) { if (!crashed) log('MEMERR ' + e.message.slice(0, 100)); }
    busy = false;
  };
  const url = base + `index.html?quality=${opt.quality}&touch=1&args=${opt.args}`;
  log('open ' + url);
  await page.goto(url);
  const tick = setInterval(sample, 2000);
  try {
    await page.waitForSelector('#play', { state: 'visible', timeout: 600000 });
  } catch (e) {
    log('PLAY never showed: ' + await page.textContent('#status').catch(() => '?'));
    crashed = true;
  }
  await sample();
  log('loader: ' + await page.textContent('#status').catch(() => '?'));
  if (!crashed && opt.sw) {
    await page.waitForTimeout(2000);
    // (a busy machine: the game's boot can hold the page past the click's own wait; the tap itself has landed)
    await page.click('#play', { timeout: 300000 }).catch(e => log('click: ' + String(e.message).split('\n')[0] + ' (carrying on)'));
    setPhase('title');
    // the engine registers the service worker once started
    let sw = '';
    for (let i = 0; i < 60 && !/activated/.test(sw); i++) {
      await page.waitForTimeout(5000);
      sw = await page.evaluate(async () => { const r = await navigator.serviceWorker.getRegistration(); return r ? 'registered, ' + (r.active ? r.active.state : 'not active') + (navigator.serviceWorker.controller ? ', controlling' : '') : 'none'; }).catch(e => e.message);
    }
    log('service worker: ' + sw);
    setPhase('reload');
    await page.reload();
    await page.waitForSelector('#play', { state: 'visible', timeout: 600000 }).catch(() => { crashed = true; });
    await sample();
    log('loader: ' + await page.textContent('#status').catch(() => '?'));
    log('cached: ' + await page.evaluate(async () => { const out = []; for (const k of await caches.keys()) out.push(k + ': ' + (await (await caches.open(k)).keys()).length + ' files'); return out.join(', '); }).catch(e => e.message));
  } else if (!crashed && !opt.bootOnly) {
    await page.waitForTimeout(2000);
    // (a busy machine: the game's boot can hold the page past the click's own wait; the tap itself has landed)
    await page.click('#play', { timeout: 300000 }).catch(e => log('click: ' + String(e.message).split('\n')[0] + ' (carrying on)'));
    setPhase('title');
    const end = Date.now() + (+opt.secs) * 1000;
    let i = 0;
    while (Date.now() < end && !crashed) {
      await new Promise(r => setTimeout(r, 1000));
      if (introEnd && Date.now() - introEnd > (+opt.after) * 1000) { log(`${opt.after}s of gameplay after the intro: done`); break; }
      if (opt.shots && ++i % 60 === 0) await page.screenshot({ path: `${opt.shots}_${i}.png` }).catch(() => {});
    }
    if (!introSeen && /--mem-log/.test(opt.args)) log('note: no "[mem] New Game pressed" line seen (intro not reached, or --no-cutscenes)');
  }
  clearInterval(tick);
  await sample();
  const audioBy = crashed ? lastAudioBy : await page.evaluate(() => window.__audio.by).catch(() => lastAudioBy);
  await browser.close().catch(() => {});
  if (server) server.close();

  // --- summary ---
  console.log('\n===== SUMMARY (MB) =====');
  console.log('phase      peak wasm  (needed)   peak js  (array bufs)   renderer rss   all chromium rss');
  for (const p of ['boot', 'title', 'intro', 'gameplay', 'reload']) {
    const k = peaks[p]; if (!k) continue;
    console.log(p.padEnd(10) + String(MB(k.wasm || 0)).padStart(10) + String(k.need ? MB(k.need) : '-').padStart(10) + String(MB(k.js || 0)).padStart(10) + String(k.ab ? MB(k.ab) : '-').padStart(14) + String(k.rss ? MB(k.rss) : '-').padStart(15) + String(k.all ? MB(k.all) : '-').padStart(19));
  }
  const all = k => Math.max(0, ...Object.values(peaks).map(p => p[k] || 0));
  console.log('(js includes ArrayBuffers: the game data in the file system, Web Audio buffers; not the wasm heap)');
  console.log(`overall    wasm ${MB(all('wasm'))}  js ${MB(all('js'))}  rss ${MB(all('rss'))}  audio samples ${MB(all('audio'))}${crashed ? '   (PAGE CRASHED / FAILED)' : ''}`);
  if (audioBy) {
    console.log('\nWeb Audio buffers by length (sample registrations, and the copy made for each play), most first:');
    for (const [k, n] of Object.entries(audioBy).sort((a, b) => b[1] - a[1]).slice(0, 10)) console.log(`  ${String(n).padStart(6)} x ${k}`);
  }
  console.log(`\nwasm growths (${growths.length}), biggest first:`);
  for (const g of [...growths].sort((a, b) => (b.to - b.from) - (a.to - a.from)).slice(0, +opt.top || 12)) {
    console.log(`  ${g.t}s [${g.phase}] +${MB(g.to - g.from)} -> ${MB(g.to)} MB (needed ${MB(g.need)}), after:`);
    for (const l of g.before) console.log('      ' + l);
  }
  console.log('\nwasm growth timeline (time, heap, needed): ' + growths.map(g => `${g.t}s ${MB(g.to)}/${MB(g.need)}`).join(', '));
  console.log('"needed" is the top of the malloc arena when it grew: how close the run came to the next step.');
  process.exit(crashed ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
