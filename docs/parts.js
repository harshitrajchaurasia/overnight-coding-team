// The machines, what goes in and out of each, and the window that opens when you click a room or a task.
const ART = {
  worker: '<svg class="arm" viewBox="0 0 90 90" aria-hidden="true"><path class="base" d="M8 82h38v6H8zM20 62h14v20H20z"/><path class="crate" d="M58 66h24v22H58z"/><g class="a1"><path d="M27 62 36 28"/><g class="a2"><path d="M36 28 68 40"/><path class="grip" d="m68 40-5 10M68 40l8 8"/><circle cx="36" cy="28" r="5"/></g><circle cx="27" cy="62" r="6"/></g></svg>',
  verifier: '<svg viewBox="0 0 150 74" aria-hidden="true"><path class="frame" d="M26 72V14a8 8 0 0 1 8-8h82a8 8 0 0 1 8 8v58"/><path class="frame" d="M4 72h142"/><path class="head" d="M56 0h38v13H56z"/><path class="crate" d="M56 38h38v30H56z"/><path class="beam" d="M34 14h82"/></svg>',
  reviewer: '<svg viewBox="32 0 86 74" aria-hidden="true"><path class="sheet" d="M46 4h58v68H46z"/><path class="text" d="M54 16h40M54 26h32M54 36h42M54 46h28M54 56h38"/><g class="lens"><circle cx="70" cy="26" r="14"/><path d="m80 36 14 14"/></g></svg>',
  boss: '<svg viewBox="0 0 120 90" aria-hidden="true"><g class="screens"><path d="M4 6h32v22H4z"/><path d="M44 6h32v22H44z"/><path d="M84 6h32v22H84z"/></g><path class="line" d="M60 33v6"/><path class="head" d="M47 38h26v18H47zM42 60h36l5 13H37z"/><path class="dark" d="M52 44h5v5h-5zM63 44h5v5h-5z"/><path class="base" d="M6 73h108v6H6zM16 79h7v10h-7zM97 79h7v10h-7z"/></svg>',
  guard: '<svg viewBox="0 0 120 90" aria-hidden="true"><path class="base" d="M12 38h16v44H12zM4 82h112v6H4z"/><path class="bad" d="M62 60h24v22H62z"/><g class="barrier"><path class="paper" d="M20 40h94v11H20z"/><path class="bad" d="M34 40h14v11H34zM62 40h14v11H62zM90 40h14v11H90z"/><circle class="head" cx="20" cy="45" r="8"/></g></svg>',
  inspector: '<svg viewBox="0 0 120 90" aria-hidden="true"><path class="text" d="M58 14h52M58 28h38M58 42h50M58 56h30M58 70h46"/><g class="torch"><path class="glow" d="M34 45 116 18v54z"/><path class="head" d="M6 39h22l10-5v22l-10-5H6z"/></g></svg>',
  autopilot: '<svg class="clock" viewBox="0 0 40 40" aria-hidden="true"><circle cx="20" cy="20" r="17"/><path d="M20 5v4M20 31v4M5 20h4M31 20h4"/><path class="hand" d="M20 20V9"/></svg>',
  queue: '<svg viewBox="0 0 120 90" aria-hidden="true"><path class="lamp" d="M14 56h27v22H14zM46 56h27v22H46zM78 56h27v22H78zM14 29h27v22H14zM46 29h27v22H46zM14 2h27v22H14z"/><path class="base" d="M4 80h112v6H4z"/></svg>',
  app: '<svg viewBox="0 0 120 90" aria-hidden="true"><path class="paper" d="M8 6h104v78H8z"/><path class="base" d="M8 6h104v13H8z"/><path class="lamp" d="M16 28h26v21H16zM47 28h26v21H47zM78 28h26v21H78zM16 55h26v21H16zM47 55h26v21H47z"/></svg>',
  you: '<svg class="house awake" viewBox="0 0 80 64" aria-hidden="true"><path class="roof" d="M4 32 40 5l36 27z"/><path class="body" d="M12 31h56v32H12z"/><path class="pane" d="M22 38h15v13H22z"/><path class="door" d="M47 40h12v23H47z"/></svg>' };
ART.last = ART.worker.replace('"arm"', '"arm strong"');

// in the order a task meets them. in and out: what the machine gets and gives (bad: it sends work back)
const REPO = 'https://github.com/harshitrajchaurasia/overnight-coding-team/blob/main/';
const PARTS = {
  you: { name: 'You', job: 'Give the wish, make the decisions', in: ['A question', '"Should a refund also restock the item?"'], out: ['Your decision', 'The task carries on'], model: 'A human', why: 'One open question never stops the other tasks.' },
  boss: { name: 'Superboss', job: 'Plans, checks and merges', in: ['A vague wish', '"Better invoice numbers"'], out: ['A clear task', '4 points anyone can check'], model: 'The strongest you have', mine: 'opus', why: 'Vague tasks in, bad code out. Judgement matters most here.', link: ['See its routine', 'factory/AUTOPILOT.md'] },
  queue: { name: 'Queue', job: 'Keeps the next tasks ready', in: ['Clear tasks', 'From the boss'], out: ['The next task', 'To the first free worker'], model: 'No AI, a text file', why: 'A full queue keeps the workers busy all night.', link: ['See the script', 'factory/queue.sh'] },
  autopilot: { name: 'Autopilot', job: 'Wakes up every 10 minutes', in: ['Worker 2 crashed', 'At 03:46'], out: ['Started again', 'At 03:50, while you sleep'], model: 'No AI, a timer', mine: 'autopilot.sh', why: 'Something that never sleeps has to be simple.', link: ['See the script', 'factory/autopilot.sh'] },
  worker: { name: 'Worker', job: 'Builds one task in its own copy of the app', in: ['A clear task', 'Excel export'], out: ['New code', 'With its own tests'], model: 'Fast and affordable', mine: 'auto', why: 'It does most of the typing. The checks catch a weak first draft.', link: ['See the runner', 'factory/run-task.sh'] },
  guard: { name: 'Guard', job: 'Refuses lazy code before it is saved', in: ['A shortcut', '"TODO: handle empty search"'], out: ['Refused', 'The worker writes the real code'], bad: 1, model: 'No AI, a script', mine: 'factory_guard.py', why: 'Stopping a shortcut is cheaper than finding it later.', link: ['See the script', '.cursor/hooks/factory_guard.py'] },
  verifier: { name: 'Verifier', job: 'Runs every test again', in: ['"I am done"', 'Says the worker'], out: ['1 test fails', 'Back to the worker'], bad: 1, model: 'No AI, a script', mine: 'gate.sh', why: 'Tests give the same answer every time, for free.', link: ['See the script', 'factory/gate.sh'] },
  reviewer: { name: 'Reviewer', job: 'Compares the work with the task', in: ['Tests pass', 'Excel export'], out: ['"No totals row"', 'Back to the worker'], bad: 1, model: 'Strong, from another maker than the worker', mine: 'gpt-5.3-codex-high', why: 'Two different makers are less likely to miss the same mistake.' },
  last: { name: 'Last try', job: 'Takes over the hard tasks', in: ['Failed several times', 'Same task, same goal'], out: ['One stronger try', 'With a better model'], model: 'One size stronger than the worker', mine: 'claude-sonnet-5-5-high', why: 'You pay for the better model only when a task needs it.' },
  inspector: { name: 'Inspector', job: 'Looks for hidden problems', in: ['The whole app', 'It may look, not touch'], out: ['A finding', '"Sign-in can be tried without limit"'], model: 'The cheapest that can read code', mine: 'auto', why: 'It is often wrong, so the boss confirms every finding.', link: ['See the inspections', 'factory/audits'] },
  app: { name: 'The app', job: 'Collects the finished work', in: ['Tests pass', 'And the reviewer agrees'], out: ['Merged', 'Only the boss can do this'], model: 'No AI', why: 'Whatever is in here has passed two judges and the boss.' } };
const ROOM = { owner: 'you', boss: 'boss', done: 'app', queue: 'queue', check: 'verifier', review: 'reviewer', pilot: 'autopilot' }, roomPart = s => ROOM[s] || 'worker';
const paper = ([a, b], c = '') => `<span class="paper-card ${c}"><b>${a}</b><small>${b}</small></span>`, lane = c => `<span class="lane ${c}"><i></i></span>`;
const flow = p => `<span class="flow">${paper(PARTS[p].in)}${lane('')}<span class="machine on">${ART[p]}</span>${lane('out' + (PARTS[p].bad ? ' bad' : ''))}${paper(PARTS[p].out, PARTS[p].bad ? 'bad' : 'good')}</span>`;

// ---- the agents, one floor for each size of model
const FLOORS = [[3, 'Strongest model', 'Claude Opus', ['boss']], [2, 'Strong model', 'For second opinions', ['reviewer', 'last']], [1, 'Affordable model', 'Claude Sonnet or Cursor auto', ['worker', 'inspector']], [0, 'No AI', 'Just scripts', ['verifier', 'guard', 'autopilot']]];
const BULB = '<svg viewBox="0 0 24 32" aria-hidden="true"><path d="M12 1a10 10 0 0 0-6 18v4h12v-4A10 10 0 0 0 12 1zM7 25h10v3H7zM9 29h6v2H9z"/></svg>';
$('floors').innerHTML = FLOORS.map(([n, title, line, rooms]) => `<li class="level l${n}"><div class="tier"><span class="bulbs" aria-hidden="true">${[1, 2, 3].map(i => `<i${i <= n ? ' class="lit"' : ''}>${BULB}</i>`).join('')}</span><h3>${title}</h3><p>${line}</p></div>` +
  rooms.map(p => `<button class="room on" data-part="${p}"><span class="pic">${ART[p]}</span><b>${PARTS[p].name}</b></button>`).join('') + '</li>').join('');
for (const e of document.querySelectorAll('[data-art]')) e.innerHTML = e.dataset.art.split(' ').map(a => ART[a]).join('');

// ---- the window
const box = $('box'), inside = $('inside');
function look(html, name) { const was = box.open; inside.innerHTML = html; box.setAttribute('aria-label', name); if (was) (inside.querySelector('.go') || box.querySelector('.shut')).focus(); else box.showModal(); box.scrollTop = 0; }
function openPart(p) {
  const o = PARTS[p], keys = Object.keys(PARTS), i = keys.indexOf(p), step = (j, t, c) => keys[j] ? `<button class="step ${c}" data-part="${keys[j]}"><small>${t}</small>${PARTS[keys[j]].name}</button>` : '<span></span>';
  look(`<h2>${o.name}</h2><p class="job">${o.job}</p>${flow(p)}<div class="facts"><div><h3>Model behind it</h3><p><b>${o.model}</b></p>${o.mine ? `<p>In my factory: <code>${o.mine}</code></p>` : ''}</div><div><h3>Why</h3><p>${o.why}</p>${o.link ? `<p><a href="${REPO + o.link[1]}">${o.link[0]}</a></p>` : ''}</div></div><div class="steps-nav">${step(i - 1, 'Before', '')}${step(i + 1, 'Next', 'go')}</div>`, o.name);
}
// a task: every machine it visited. Press one to move the night to that minute
function openTask(k) {
  const trip = E.filter(e => e[1] === k).map(e => ({ m: e[0], s: e[2], note: e[3], bad: e[5], art: /guard refuses/.test(e[4]) ? 'guard' : /autopilot finds/.test(e[4]) ? 'autopilot' : roomPart(e[2]) }));
  for (const t of trip) if (t.art === 'guard') t.note = 'Guard refuses a "TODO"';
  if (!'si'.includes(k)) trip.unshift({ m: 0, s: 'queue', note: 'Ready to start', art: 'queue' });
  if (at[k]?.m === 541) trip.push({ m: 540, s: 'w4', note: at[k].note, art: 'worker' });
  const here = trip.findLastIndex(t => t.m <= now);
  look(`<h2>${TASKS[k][0]}</h2><p class="job">The way of one task through the factory. Press a stop to go there.</p><ol class="trip" style="--n:${trip.length > 6 ? Math.ceil(trip.length / 2) : trip.length}">` + trip.map((t, i) =>
    `<li><button data-m="${t.m}" class="${t.bad ? 'bad' : t.s === 'done' ? 'good' : t.s === 'owner' ? 'ask' : ''}${i > here ? ' later' : ''}${i === here ? ' here' : ''}"${i === here ? ' aria-current="step"' : ''}><span class="pic on">${ART[t.art]}</span><time>${clock(t.m)}</time><b>${NAMES[t.s]}</b><small>${t.note}</small></button></li>`).join('') + '</ol>', TASKS[k][0]);
}
document.addEventListener('click', e => {
  const b = e.target.closest('.shut, [data-open], [data-part], [data-m], [data-k], .board [data-s]'); if (e.target.matches('dialog')) e.target.close(); if (!b) return;
  if (b.matches('.shut')) b.closest('dialog').close(); else if (b.dataset.open) $(b.dataset.open).showModal(); else
  if (b.dataset.m) { now = +b.dataset.m; hold = 0; box.close(); if (!timer) stop(); draw(); toFactory(); }
  else if (b.dataset.k) { picked = b.dataset.k; draw(); openTask(picked); }
  else openPart(b.dataset.part || roomPart(b.dataset.s));
});

// ---- the whole night in one picture: a row for each task
const pct = m => m / 5.4 + '%', KIND = { back: 'Sent back', done: 'Merged', ask: 'Waits for you', '': 'In progress' };
$('night').innerHTML = Object.keys(TASKS).filter(k => !'si'.includes(k)).map(k => { const L = E.filter(e => e[1] === k);
  const bars = []; L.forEach((e, i) => { const end = L[i + 1]?.[0] ?? 540, c = e[5] ? 'back' : e[2] === 'done' ? 'done' : e[2] === 'owner' ? 'ask' : '', last = bars.at(-1); if (last?.c === c) last.end = end; else bars.push({ c, from: e[0], end }); });
  return `<button class="row" data-k="${k}"><span>${TASKS[k][0]}</span><span class="track">${bars.map(b => `<i class="${b.c}" style="left:${pct(b.from)};width:calc(${pct(b.end - b.from)} - 3px)" title="${KIND[b.c]}, ${clock(b.from)} to ${clock(b.end)}"></i>`).join('')}</span></button>`; }).join('') +
  `<div class="hours" aria-hidden="true">${[0, 120, 240, 360, 480].map(m => `<span style="left:${pct(m)}">${clock(m)}</span>`).join('')}</div><div class="over" aria-hidden="true"><div class="pause" style="left:${pct(DARK[0])};width:${pct(DARK[1] - DARK[0])}"><span>Usage limit</span></div></div>`;
$('kinds').innerHTML = ['', 'back', 'ask', 'done'].map(c => `<span><i class="${c}"></i>${KIND[c]}</span>`).join('');
draw();

// the sentence lights up word by word while you scroll
for (const p of document.querySelectorAll('.proof p')) p.innerHTML = p.textContent.split(' ').map((w, i) => `<span style="--i:${i}">${w}</span>`).join(' ');

// ---- one screen, one idea: a lit window shows where you are, and whatever is out of sight rests
const views = [...document.querySelectorAll('main .view')];
$('rail').innerHTML = views.map(v => { const t = v.querySelector('h1, h2')?.textContent; return `<a href="#${v.id || v.parentNode.id}" title="${{ factory: 'The factory', proof: 'Does it work?' }[v.id] || t}"></a>`; }).join('');
for (const a of $('rail').children) a.setAttribute('aria-label', a.title);
const here = new IntersectionObserver(L => L.forEach(e => $('rail').children[views.indexOf(e.target)].classList.toggle('here', e.isIntersecting)), { rootMargin: '-50% 0px -49.9% 0px' }); views.forEach(v => here.observe(v));
const rest = new IntersectionObserver(L => L.forEach(e => { e.target.classList.toggle('asleep', !e.isIntersecting); if (e.target.id === 'factory') onScreen = e.isIntersecting; })); [...views, ...document.querySelectorAll('.sep, .dawn')].forEach(v => rest.observe(v));
window.ready = true;
