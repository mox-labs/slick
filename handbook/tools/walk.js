/**
 * Goes through the handbook as a reader with too much time: every chapter, every control, at the width it is given.
 * `moved` is every figure that changed its height, and so moved the words below it. After a change to a figure, `measure: true`
 * at 390, 600, 800 and 1280 gives the `tall` of each, for `src/lib/heights.json`.
 * In the page: `const { walk } = await import('/tools/walk.js'); await walk(390)`. Programs the page printed go to port 6331.
 */
export async function walk(width, { only, send = false, measure = false } = {}) {
	const frame = Object.assign(document.createElement('iframe'), { src: measure ? '/?measure' : '/', style: `position:fixed;left:0;top:0;width:${width}px;height:900px;z-index:99;background:#fff` });
	document.body.append(frame);
	await new Promise((ok) => (frame.onload = ok));
	const win = frame.contentWindow, doc = win.document, out = { pressed: 0, chapters: 0, programs: 0, wrong: [], moved: {}, tall: {} }, seen = new Set(), heights = new Map();
	// After a frame is drawn, since a figure's height is settled then. The tab has to be in view.
	const tick = (ms = 0) => new Promise((ok) => (ms > 9 ? setTimeout(ok, ms) : win.requestAnimationFrame(() => setTimeout(ok))));
	await tick(400);
	let where = '';
	const wrong = (what) => { const s = `${where}: ${what}`; if (!out.wrong.includes(s)) out.wrong.push(s); };
	win.addEventListener('error', (e) => wrong(`error ${e.message}`));
	win.addEventListener('unhandledrejection', (e) => wrong(`rejection ${e.reason}`));
	const old = win.console.error; win.console.error = (...a) => { wrong(`console ${a.join(' ').slice(0, 200)}`); old(...a); };
	const look = (after) => {
		for (const st of doc.querySelectorAll('main .stage')) { if (st.querySelector('details[open]')) continue; const h = st.offsetHeight, was = heights.get(st); heights.set(st, h); if (was && Math.abs(h - was) > 1 && !after.startsWith('opening')) out.moved[`${where} ${st.id}`] = [...(out.moved[`${where} ${st.id}`] ?? []), `${after} ${h - was}`]; }
		if (doc.documentElement.scrollWidth > win.innerWidth) {
			const e = [...doc.querySelectorAll('main *')].find((x) => x.getBoundingClientRect().right > win.innerWidth + 1 && !x.closest('pre,.table,svg'));
			wrong(`too wide after ${after}: ${e?.className || e?.tagName}`);
		}
		const text = doc.querySelector('main').innerText.match(/.{0,30}(undefined|NaN|\[object|is not here yet).{0,30}/);
		if (text) wrong(`“${text[0]}” after ${after}`);
	};
	const ids = ['', ...new Set([...doc.querySelectorAll('nav a')].map((a) => a.getAttribute('href').slice(1)))].filter((x) => x !== 'cover' && (!only || only.includes(x)));
	for (const id of ids) {
		where = id || 'cover'; win.location.hash = id || 'cover'; await tick(60); out.chapters++;
		look('opening');
		for (const a of doc.querySelectorAll('main a[href^="#"]')) if (!doc.querySelector(`nav a[href="${a.getAttribute('href')}"]`) && !doc.getElementById(a.getAttribute('href').slice(1))) wrong(`dead link ${a.getAttribute('href')}`);
		for (const b of doc.querySelectorAll('main .term')) { b.click(); await tick(); const c = doc.querySelector('.card[role=status]'); if (!c?.innerText.trim()) wrong(`no answer for ${b.dataset.term}`); }
		doc.dispatchEvent(new win.KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
		for (const stage of doc.querySelectorAll('main .stage')) {
			const controls = () => [...stage.querySelectorAll('button')].filter((b) => !b.closest('[inert]') && !/^(Copy|Copied)$/.test(b.textContent.trim()));
			const names = () => controls().map((b) => b.getAttribute('aria-label') || b.textContent.trim().slice(0, 40));
			// Forwards, and then backwards: one control can put another away.
			for (let pass = 0; pass < 2; pass++) for (let j = 0; j < Math.min(controls().length, 40); j++) {
				const i = pass ? controls().length - 1 - j : j, b = controls()[i], name = names()[i];
				if (!b || b.disabled) continue;
				b.click(); out.pressed++; await tick(2); look(`“${name}”`);
				if (/^(Play|Go on|Let it go|Send a request)$/.test(name)) { await tick(30); const p = controls().find((x) => x.textContent.trim() === 'Pause'); p?.click(); await tick(); }
				if (!send) continue;
				const d = [...stage.querySelectorAll('details')].find((x) => x.querySelector('summary').textContent.startsWith('A TypeScript program'));
				if (d) { d.open = true; await tick(2); const t = d.querySelector('pre')?.textContent; if (t && !seen.has(t)) { seen.add(t); out.programs++; await fetch('http://127.0.0.1:6331/', { method: 'POST', body: t }); } }
			}
			for (const d of stage.querySelectorAll('details')) { d.open = true; await tick(2); look('opening a detail'); d.open = false; }
			for (const r of stage.querySelectorAll('input[type=range]')) for (let v = +r.min; v <= +r.max; v++) { r.value = v; r.dispatchEvent(new win.Event('input', { bubbles: true })); await tick(2); look(`moment ${v}`); }
			const frame = stage.firstElementChild;
			out.tall[stage.id] = [frame.offsetWidth, Math.ceil(parseFloat(frame.style.minHeight))];
		}
	}
	frame.remove();
	return out;
}
