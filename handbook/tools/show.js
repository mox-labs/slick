/** Puts chapters side by side to look at: `show('circles', 1000, 0, ['Let it go'])`, or `row(['shuffle', 'circles'])` at phone width. */
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
async function one(id, w, left, y, press, nth) {
	const f = Object.assign(document.createElement('iframe'), { className: 'pv', src: `/?p=${Math.random()}#${id}`, style: `position:fixed;left:${left}px;top:0;width:${w}px;height:${innerHeight}px;z-index:99;border:0` });
	document.body.append(f);
	await new Promise((r) => (f.onload = r)); await wait(500);
	const d = f.contentDocument, s = d.querySelectorAll('.stage')[nth];
	for (const p of press) { [...s.querySelectorAll('button')].find((b) => (b.getAttribute('aria-label') || b.textContent.trim()) === p).click(); await wait(600); }
	f.contentWindow.scrollTo(0, s.getBoundingClientRect().top + f.contentWindow.scrollY - 70 + y);
}
const clear = () => document.querySelectorAll('.pv').forEach((x) => x.remove());
export async function show(id, w = 1000, y = 0, press = [], nth = 0) { clear(); await one(id, w, 0, y, press, nth); }
export async function row(ids, y = 0) { clear(); await Promise.all(ids.map((x, i) => one(...[].concat(x).slice(0, 1), 390, i * 400, y, [].concat(x).slice(1), 0))); }
