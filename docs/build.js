// "Build your own factory": turns the choices into commands, a prompt and settings. Nothing is sent anywhere.
{
  const g = i => document.getElementById(i), clean = (v, d) => v.replace(/[^\w.\/~:-]/g, '') || d;
  const maker = m => /^(claude|opus|sonnet|haiku|fable)/i.test(m) ? 'Claude' : /^(gpt|codex|o\d)/i.test(m) ? 'GPT' : /^(gemini|grok|composer|deepseek|kimi)/i.exec(m)?.[0].toLowerCase() || '';
  const plan = () => {
    const n = +g('b-runs').value, root = clean(g('b-root').value, '~/my-app'), worker = clean(g('b-worker').value, 'auto'), last = clean(g('b-last').value, 'auto'), review = clean(g('b-review').value, 'auto');
    const slots = Math.min(n, 6), gb = Math.ceil(slots * 1.5 + 3), name = root.replace(/\/+$/, '').split('/').pop().replace(/[^\w-]/g, '') || 'my-app';
    g('b-n').textContent = n;
    const group = (part, title, line, times = 1) => `<div class="on" style="flex-grow:${1 + (times - 1) * .45}"><span class="pic">${ART[part].repeat(times)}</span><b>${title}</b><small>${line}</small></div>`;
    g('b-mine').innerHTML = group('boss', 'Superboss', 'opus') + group('worker', n > 1 ? n + ' workers' : '1 worker', worker, n) + group('verifier', 'Verifier', 'no AI') + group('reviewer', 'Reviewer', review) + group('last', 'Last try', last) + group('autopilot', 'Autopilot', 'no AI');
    const same = maker(review) && [worker, last].some(m => maker(m) === maker(review));
    g('b-advice').textContent = `Plan for about ${gb} GB of memory.` + (n > 3 ? ' That is a big first night: start with one or two workers and add more once you trust the results.' : ' A good size to start with.')
      + (same ? ` Your reviewer and a builder are both ${maker(review)} models. Pick a reviewer from another maker, so they do not miss the same mistakes.` : '') + (review === 'auto' ? ' Give the reviewer a named, strong model: it is your last check before the boss.' : '');
    g('b-get').textContent = `git clone https://github.com/harshitrajchaurasia/overnight-coding-team ~/ai-factory\nbash ~/ai-factory/install.sh ${root}\ncd ${root} && claude`;
    g('b-prompt').textContent = `Read ~/ai-factory/START-HERE-PROMPT.md and do its steps with me for this project. The kit path is ~/ai-factory and install.sh has already run. I want ${n} worker${n > 1 ? 's' : ''} at once, "${worker}" as the worker model, "${last}" for the last try and "${review}" as the reviewer. Ask me your questions in one go, prove every step works before the next one, and never spend money without my OK.`;
    g('b-env').textContent = `PROJECT_NAME=${name}\nFACTORY_RUNS=${n}      # workers at once\nFACTORY_SLOTS=${slots}     # private copies of the app\nWORKER_MODEL_DEFAULT=${worker}\nESCALATE_MODEL=${last}\nCRITIC_MODEL=${review}\nAUDIT_MODEL=auto`;
  };
  g('plan').oninput = plan; g('plan').onsubmit = e => e.preventDefault(); plan();
  for (const pre of document.querySelectorAll('.steps pre, .build pre')) {
    const b = document.createElement('button'); b.type = 'button'; b.className = 'copy'; b.textContent = 'Copy'; pre.before(b);
    b.onclick = async () => { try { await navigator.clipboard.writeText(pre.textContent); b.textContent = 'Copied'; } catch { getSelection().selectAllChildren(pre); b.textContent = 'Selected, press Ctrl+C'; } setTimeout(() => b.textContent = 'Copy', 2000); };
  }
}
