// One made-up night in the factory. Everything on screen follows from the minute, so the slider can go anywhere.
const $ = i => document.getElementById(i);
// name, points that make it "done", file it works on
const TASKS = { a: ['Password reset', 5, 'reset'], b: ['Excel export', 5, 'export'], c: ['Product search', 4, 'search'], d: ['Dark mode', 6, 'colors'], e: ['Faster home page', 4, 'home'],
  f: ['Refund button', 5, 'refund'], g: ['Weekly report', 5, 'weekly'], h: ['Invoice date fix', 3, 'date'], s: ['Security check', 3, 'read only'], i: ['Limit sign-in attempts', 4, 'limit'] };
const NAMES = { queue: 'Queue', w1: 'Worker 1', w2: 'Worker 2', w3: 'Worker 3', w4: 'Worker 4', check: 'Verifier', review: 'Reviewer', boss: 'Superboss', done: 'The app', owner: 'You' };
// minute after 22:00, task, where it goes, note, line in the story, sent back?
const E = [
  [10, 'h', 'w1', 'Building', 'The autopilot wakes and four workers start. Each gets its own copy of the app and its own database.'], [10, 'a', 'w2', 'Building'], [10, 'b', 'w3', 'Building'], [10, 'c', 'w4', 'Building'],
  [26, 'h', 'check', 'Tests running', 'Worker 1 says the invoice date is fixed. Nobody takes its word for it: the verifier runs the tests again.'], [30, 'h', 'review', 'Tests pass'], [30, 'd', 'w1', 'Building'], [36, 'h', 'boss', 'Reviewer agrees'], [41, 'h', 'done', 'First try', 'The boss has read every changed line and merges the invoice fix.'],
  [45, 'a', 'check', 'Tests running'], [50, 'a', 'w2', '2nd pass, test failed', 'A test fails in the password reset. It goes back, and a fresh worker session gets the task and the error.', 1],
  [56, 'b', 'check', 'Tests running'], [62, 'b', 'review', 'Tests pass'], [73, 'b', 'w3', '2nd pass, no totals', 'The tests pass, but the reviewer sees that the Excel export has no totals row. Back it goes.', 1],
  [82, 'c', 'w4', 'Building', 'Worker 4 tries to save "TODO: handle empty search". The guard refuses the edit, so it writes the real code.'],
  [92, 'a', 'check', 'Tests running'], [97, 'a', 'review', 'Tests pass'], [100, 'e', 'w2', 'Building'], [104, 'a', 'boss', 'Reviewer agrees'], [109, 'a', 'done', 'Second try', 'The password reset is merged.'],
  [112, 'c', 'check', 'Tests running'], [118, 'c', 'review', 'Tests pass'], [120, 'f', 'w4', 'Building'], [124, 'c', 'boss', 'Reviewer agrees'], [129, 'c', 'done', 'First try', 'The product search is merged.'],
  [135, 'b', 'check', 'Tests running'], [140, 'g', 'w3', 'Building'], [141, 'b', 'review', 'Tests pass'], [147, 'b', 'boss', 'Reviewer agrees'], [152, 'b', 'done', 'Second try', 'The Excel export is merged, now with its totals row.'],
  [172, 0, 0, 0, 'The AI plan reaches its usage limit. The lights go out, every task keeps its place, and nothing extra is bought.'],
  [290, 0, 0, 0, 'The limit resets. The autopilot notices at 02:50 and switches the factory back on.'],
  [318, 'd', 'check', 'Tests running'], [324, 'd', 'review', 'Tests pass'], [331, 'd', 'boss', 'Reviewer agrees'], [336, 'd', 'done', 'First try', 'Dark mode is merged.'],
  [346, 'e', 'w2', 'Crashed', 'Worker 2 crashes in the middle of the home page.', 1], [350, 'e', 'w2', 'Started again', 'Four minutes later the autopilot finds the crash and starts the task again.'],
  [366, 'f', 'boss', 'Has a question'], [371, 'f', 'owner', 'Needs your answer', '"Should a refund also restock the item?" That is your decision, so the boss leaves you a message and carries on.'],
  [381, 'g', 'check', 'Tests running'], [387, 'g', 'review', 'Tests pass'], [394, 'g', 'boss', 'Reviewer agrees'], [399, 'g', 'done', 'First try', 'The weekly sales report is merged.'],
  [410, 's', 'w1', 'Read only', 'The queue is empty, so a free worker inspects the app for security problems. It may look but not touch.'],
  [431, 'e', 'check', 'Tests running'], [434, 's', 'boss', 'One finding'], [437, 'e', 'review', 'Tests pass'], [442, 'i', 'queue', 'For tomorrow', 'It found that sign-in can be tried without limit. The boss confirms it in the code and writes a new task.'],
  [444, 'e', 'boss', 'Reviewer agrees'], [449, 'e', 'done', 'Second try', 'The faster home page is merged.'],
  [500, 0, 0, 0, 'The boss runs every test once more on the finished app and puts it live.'],
  [540, 0, 0, 0, 'Good morning. Seven tasks are live. One needs you: should a refund also restock the item?']];
const START = 'Your list is now eight clear tasks. You close your laptop.';
const DARK = [172, 290], calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
const clock = m => String((22 + Math.floor(m / 60)) % 24).padStart(2, '0') + ':' + String(Math.floor(m % 60)).padStart(2, '0');
const node = (t, x, c) => { const e = document.createElement(t); if (x) e.textContent = x; if (c) e.className = c; return e; };
let now = 0, timer, picked, answer, hold = 0, at = {};

// ---- build the parts that repeat
for (let i = 1; i < 5; i++) {
  const w = node('section', 0, 'bay worker'); w.dataset.s = 'w' + i;
  w.innerHTML = `<svg class="arm" viewBox="0 0 90 90" aria-hidden="true"><path class="base" d="M8 82h38v6H8zM20 62h14v20H20z"/><path class="crate" d="M58 66h24v22H58z"/><g class="a1"><path d="M27 62 36 28"/><g class="a2"><path d="M36 28 68 40"/><path class="grip" d="m68 40-5 10M68 40l8 8"/><circle cx="36" cy="28" r="5"/></g><circle cx="27" cy="62" r="6"/></g></svg><div><h2><a href="#who-workers">Worker ${i}</a></h2><div class="slot"></div><p class="screen"></p><div class="points" aria-hidden="true"></div></div>`;
  $('floor').append(w);
}
const bay = Object.fromEntries([...document.querySelectorAll('[data-s]')].map(b => [b.dataset.s, b])), part = (s, c) => bay[s].querySelector(c);
const card = {}, screen = {}, away = new Map();  // away: tasks travelling on a belt right now
for (const k in TASKS) {
  const b = card[k] = node('button', 0, 'task'); b.type = 'button'; b.dataset.k = k; b.append(node('span', TASKS[k][0]), node('small'));
  b.onclick = () => { picked = picked === k ? null : k; draw(); if (picked) $('about').scrollIntoView({ block: 'nearest', behavior: calm ? 'auto' : 'smooth' }); };
  if (!'si'.includes(k)) $('screens').append(screen[k] = node('i'));
}

// ---- where everything is at a given minute
function state() {
  const st = {};
  for (const k in TASKS) if (!'si'.includes(k)) st[k] = { s: 'queue', note: 'Ready to start', m: 0, pass: 1 };
  for (const [m, k, s, note, , back] of E) { if (m > now) break; if (!k) continue; const o = st[k];
    st[k] = { s, note, back, m, from: o?.s === s && !back ? o.from : m, pass: (o?.pass || 1) + (back ? 1 : 0) }; }
  if (st.s && now >= 442) delete st.s;
  if (now >= 540 && answer) st.f = { s: 'w4', note: 'Your answer: ' + answer, m: 541, from: 541, pass: 1 };
  for (const k in st) { const n = E.find(e => e[1] === k && e[0] > now && (e[2] !== st[k].s || e[5])); const gap = st[k].from < DARK[0] && (n?.[0] || 0) > DARK[1] ? DARK[1] - DARK[0] : 0, t = gap && now > DARK[0] ? Math.max(DARK[0], now - gap) : now;
    st[k].p = n ? Math.min(1, (t - st[k].from) / (n[0] - gap - st[k].from)) : 0; }
  return st;
}
const typed = (k, o) => { const [, n, f] = TASKS[k];  // what a worker does right now
  if (o.note === 'Crashed') return 'process ended'; if (o.m === 541) return 'reads your answer'; if (k === 's') return ['reads sign-in', 'tries passwords', 'writes finding'][Math.min(2, Math.floor(o.p * 3))];
  if (k === 'c' && now >= 82 && now < 87) return 'edit refused';
  const L = [o.pass > 1 ? 'reads the report' : 'reads the task', `opens copy 33${o.s[1]}0`, `edits ${f}.ts`, `adds ${f} test`, 'runs its tests', `ticks ${n} of ${n}`]; return L[Math.min(5, Math.floor(o.p * 6))]; };
const GATE = ['Code and types', 'All unit tests', 'Tries the page', 'No skipped tests'], READ = ['Reads the task', 'Reads every change', 'Marks each point', 'Gives a verdict'];

// ---- draw
const SKY = [[0, '#2b2a5e', '#d9776b'], [80, '#12183f', '#4a3f7d'], [300, '#0b102f', '#1f2960'], [430, '#1c2c66', '#8a5f86'], [540, '#2d62a3', '#f3b27a']];
function sky() {
  let i = 1; while (SKY[i][0] < now) i++; const [m0, a, b] = SKY[i - 1], [m1, c, d] = SKY[i], p = 100 * (now - m0) / (m1 - m0), t = now / 540, s = $('sky').style;
  s.setProperty('--sky1', `color-mix(in oklab, ${c} ${p}%, ${a})`); s.setProperty('--sky2', `color-mix(in oklab, ${d} ${p}%, ${b})`);
  s.setProperty('--mx', 80 + t * 12 + '%'); s.setProperty('--my', 3.2 - Math.sin(t * Math.PI) * 2.4 + 'rem'); s.setProperty('--mo', Math.min(1, (540 - now) / 120));
}
const text = (e, t) => { if (e.textContent !== t) e.textContent = t; };
function draw() {
  sky(); text($('clock'), clock(now)); $('time').value = now; $('time').setAttribute('aria-valuetext', clock(now));
  const was = at, dark = now >= DARK[0] && now < DARK[1], held = document.activeElement; at = state();
  const lines = [[0, START], ...E.filter(e => e[0] <= now && e[4]).map(e => [e[0], e[4]])];
  if (now >= 540 && answer) lines.push([541, `You answered "${answer}". Worker 4 starts on the Refund button with that written into the task.`]);
  text($('now'), lines.at(-1)[1]); $('ask').hidden = !(now >= 540 && !answer);
  $('board').classList.toggle('dark', dark); $('board').classList.toggle('run', !!timer && !dark);

  // tasks move to their machine, in the order they arrived
  const moved = [];
  for (const s in bay) { const slot = part(s, '.slot'); if (!slot) continue;
    const want = Object.keys(at).filter(k => at[k].s === s).sort((x, y) => at[x].m - at[y].m).map(k => card[k]);
    if (want.length !== slot.children.length || want.some((c, i) => slot.children[i] !== c)) slot.replaceChildren(...want);
    bay[s].classList.toggle('on', s === 'pilot' || !dark && (want.length > 0 && s !== 'queue' || s === 'boss') && !want.some(c => at[c.dataset.k].note === 'Crashed')); }
  for (const k in at) { const o = at[k], b = card[k]; text(b.lastChild, dark && o.s[0] === 'w' ? 'Paused' : o.note);
    b.className = 'task' + (o.back ? ' back' : '') + (o.s === 'owner' ? ' ask' : '') + (picked === k ? ' on' : '') + (away.has(k) ? ' coming' : ''); b.setAttribute('aria-pressed', picked === k);
    if (screen[k]) screen[k].className = o.back ? 'back' : o.s === 'done' ? 'done' : o.s === 'owner' ? 'ask' : o.s === 'queue' || dark ? '' : 'busy';
    if (was[k] && was[k].s !== o.s) moved.push([k, was[k].s, o.s]); }
  if (held?.dataset?.k && document.activeElement !== held && held.isConnected) held.focus({ preventScroll: true });
  if (timer && !calm && moved.length < 5) moved.forEach(m => carry(...m));

  for (let i = 1; i < 5; i++) { const s = 'w' + i, k = Object.keys(at).find(k => at[k].s === s), o = at[k];
    text(part(s, '.screen'), dark ? 'paused' : k ? typed(k, o) : 'free'); part(s, '.screen').classList.toggle('no', !!o && /refused|ended/.test(typed(k, o)));
    const n = k ? TASKS[k][1] : 0, full = k ? Math.floor((o.pass > 1 ? .5 + o.p / 2 : o.p) * n) : 0, P = part(s, '.points'); if (P.children.length !== n) P.replaceChildren(...Array.from({ length: n }, () => node('i'))); [...P.children].forEach((c, j) => c.className = j < full ? 'ok' : ''); }
  for (const [s, L] of [['check', GATE], ['review', READ]]) { const k = Object.keys(at).find(k => at[k].s === s), U = part(s, '.checks'); if (!U.children.length) U.append(...L.map(t => node('li', t)));
    [...U.children].forEach((l, i) => l.className = k && at[k].p * 4 > i ? 'ok' : ''); }

  const mine = Object.keys(at).find(k => at[k].s === 'boss');
  text($('boss'), dark ? 'Out of usage until 02:50' : mine ? (mine === 'f' ? 'Decides this one is for you' : mine === 's' ? 'Checks the finding in the code' : 'Reads every changed line') : now >= 540 ? 'The night report is ready' : now >= 500 ? 'Puts the app live' : now < 10 ? 'Has written eight tasks' : 'Waits for finished work');
  text($('you'), now >= 540 ? (answer ? 'Answered, off to coffee' : 'Awake, one question') : now < 25 ? 'Going to bed' : 'Asleep'); bay.owner.classList.toggle('awake', now >= 520 || now < 25);
  const next = 10 - Math.floor(now % 10); $('hand').style.transform = `rotate(${now % 10 * 36}deg)`;
  text($('pilot'), dark ? `Everything else is off. I look again in ${next} min.` : `Starts tasks, restarts crashes, waits out limits. Wakes again in ${next} min.`);

  if ($('log').children.length !== lines.length || lines.length === 1) $('log').replaceChildren(...lines.reverse().map(([m, t]) => { const l = node('li'); l.append(node('b', clock(m)), t); return l; }));
  about();
}
let told;
function about() {
  const box = $('about'), key = picked + '/' + (picked ? E.filter(e => e[1] === picked && e[0] <= now).length : 0) + answer; if (key === told) return; told = key;
  const u = node('ul');
  if (picked) { u.id = 'log2'; E.filter(e => e[1] === picked && e[0] <= now).forEach(e => { const l = node('li'); l.append(node('b', clock(e[0])), NAMES[e[2]] + '. ' + e[3]); u.append(l); });
    const b = node('button', 'Back to the rules', 'link'); b.onclick = () => { picked = null; draw(); }; box.replaceChildren(node('h2', TASKS[picked][0]), u.children.length ? u : node('p', 'Not started yet. Press play, or drag the time.'), b); return; }
  ['A task says exactly what "done" looks like before anyone starts.', 'The worker never decides it is finished.', 'The one who builds and the one who judges are different AIs.', 'Failed work restarts in a fresh session with the error, up to a limit.', 'Only the boss can merge or put the app live.', 'No extra AI usage is bought without your yes.'].forEach(t => u.append(node('li', t)));
  box.replaceChildren(node('h2', 'The rules'), u);
}

// ---- belts, measured from where the machines stand
let R = {}, wide;
function lay() {
  const o = $('board').getBoundingClientRect(); wide = !matchMedia('(max-width: 1270px)').matches;
  for (const s in bay) { const r = bay[s].getBoundingClientRect(); R[s] = { l: r.left - o.left, r: r.right - o.left, t: r.top - o.top, b: r.bottom - o.top, x: r.left - o.left + r.width / 2, y: r.top - o.top + r.height / 2 }; }
  $('belts').replaceChildren(); if (!wide) return;
  R.cy = (R.w1.b + R.w3.t) / 2; R.gy = (R.boss.b + R.queue.t) / 2; R.by = (R.queue.b + R.pilot.t) / 2; R.gx = (R.queue.r + R.w1.l) / 2;
  const { gx, gy, by, cy, w1, w2, w3, check, review } = R;
  const P = [['queue', 'check'], ['check', 'review'], ['review', 'boss'], ['boss', 'done'], ['boss', 'queue']].map(([a, b]) => [road(a, b), '']);
  P.push([`M${w1.x} ${w1.b}V${w3.t}`, ''], [`M${w2.x} ${w2.b}V${w3.t}`, ''], [`M${gx} ${cy}V${gy}`, ''], [road('boss', 'owner'), 'wire'], [`M${review.x} ${review.b}V${by}H${gx}V${cy + 8}`, 'return'], [`M${check.x} ${check.b}V${by}`, 'return']);
  for (const layer of ['bed', 'rollers']) for (const [d, c] of [...P].reverse()) { const p = document.createElementNS('http://www.w3.org/2000/svg', 'path'); p.setAttribute('d', d); p.setAttribute('class', layer + ' ' + c); $('belts').append(p); }
}
function road(a, b) {
  const A = R[a], B = R[b], { cy, gy, by, gx } = R, line = p => 'M' + p.map(q => q.map(Math.round).join(' ')).join('L'), edge = w => w.y < cy ? w.b : w.t;
  if (!wide) return line([[A.x, A.y], [B.x, B.y]]);
  const x1 = R.boss.l + 60, x2 = R.boss.r - 60, W = a[0] === 'w', out = [[A.x, edge(A)], [A.x, cy]];
  if (W && b === 'check') return line([...out, [B.l, cy]]);
  if (W) return line([...out, [gx, cy], [gx, gy], [x1, gy], [x1, R.boss.b]]);
  if (a === 'queue') return line(b === 'check' ? [[A.r, cy], [B.l, cy]] : [[A.r, cy], [B.x, cy], [B.x, edge(B)]]);
  if (b[0] === 'w' && a !== 'owner') return line([[A.x, A.b], [A.x, by], [gx, by], [gx, cy], [B.x, cy], [B.x, edge(B)]]);
  if (a === 'check') return line([[A.r, cy], [B.l, cy]]);
  if (a === 'review') return line([[A.x, A.t], [A.x, gy], [x2, gy], [x2, B.b]]);
  if (b === 'queue') return line([[x1, A.b], [x1, gy], [B.x, gy], [B.x, B.t]]);
  if (b === 'done') return line([[A.r, A.y], [B.l, A.y]]);
  return line([[A.l, A.y], [B.r, A.y]]);
}
function carry(k, a, b) {
  const c = node('div', TASKS[k][0], 'crate-on-belt' + (at[k].back ? ' back' : '')); c.style.offsetPath = `path('${road(a, b)}')`; away.get(k)?.remove(); away.set(k, c); $('board').append(c); card[k].classList.add('coming');
  c.animate([{ offsetDistance: '0%' }, { offsetDistance: '100%' }], { duration: at[k].back ? 1300 : 850, easing: 'ease-in-out' }).onfinish = () => { c.remove(); if (away.get(k) === c) { away.delete(k); card[k].classList.remove('coming'); } };
}

// ---- controls
const stop = () => { clearInterval(timer); timer = 0; $('play').textContent = now >= 540 ? 'Play again' : 'Play the night'; };
$('play').onclick = () => { if (timer) { stop(); return draw(); } if (now >= 540) { now = 0; answer = null; } hold = 0; $('play').textContent = 'Pause'; if (!wide || bay.pilot.getBoundingClientRect().bottom > innerHeight) document.querySelector('.bar').scrollIntoView({ behavior: calm ? 'auto' : 'smooth' }); timer = setInterval(tick, 60); draw(); };
// quick through the quiet hours, with a stop to read whenever something is said
function tick() {
  if (hold > 0) return hold--; const next = E.find(e => e[0] > now)[0]; now = Math.min(next, now + (next - now > 40 ? 5 : 2)); if (now >= 540) stop(); draw();
  if (now === next) hold = E.some(e => e[0] === now && e[4]) ? 26 : 8;
}
for (const b of $('ask').children) b.onclick = () => { answer = b.dataset.a === 'yes' ? 'yes, restock it' : 'no, leave the stock'; draw(); $('play').focus({ preventScroll: true }); };
$('time').oninput = e => { now = +e.target.value; hold = 0; if (now < 540) answer = null; draw(); if (!timer) stop(); }; $('end').onclick = () => { now = 540; stop(); draw(); };
draw(); new ResizeObserver(lay).observe($('board')); document.fonts.ready.then(lay); window.ready = true;
