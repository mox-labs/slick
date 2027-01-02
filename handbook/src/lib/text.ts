import { markOf } from './mark';

const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const TYPES: Record<string, string> = { SurveyDocument: 'x.SurveyDocument', QueryRows: 'x.QueryRows', TooSlow: 'x.TooSlow', TestsPass: 'x.TestsPass' };
/** A name of a condition or a type carries the same mark in the text as on its chip. */
const code = (s: string) => {
	const name = TYPES[s] ?? (/^[a-z]+(-[a-z]+)*$/.test(s) && /^(draft|best|approved|shipped|reviewed|drafted|measured|.*-(selected|written|pass|sent|done|asked|approved|published|ended|deployed))$/.test(s) ? s : '');
	return `<code>${name ? `<svg class="g" viewBox="0 0 12 12" aria-hidden="true"><path d="${markOf(name)}"/></svg>` : ''}${s}</code>`;
};
export function inline(s: string): string {
	return s.split(/(`[^`]+`)/).map((p) => p.startsWith('`') ? code(esc(p.slice(1, -1))) : esc(p).replace(/'/g, '’')
		.replace(/\[\[([^\]|]+)(?:\|([^\]]+))?\]\]/g, (_, shown, term) => `<button class="term" data-term="${(term ?? shown).toLowerCase()}">${shown}</button>`)
		.replace(/\[([^\]]+)\]\(([^)]+)\)/g, '<a href="$2">$1</a>')
		.replace(/\*\*([^*]+)\*\*/g, '<b>$1</b>').replace(/\*([^*]+)\*/g, '<i>$1</i>')).join('');
}
export type Block = { html: string } | { figure: string } | { why: string[] };
/** The little Markdown this book uses: paragraphs, `##`, lists, tables, code, a whole-paragraph aside in *stars*, figures, and reasons by their id (`::why names`). */
export function blocks(text: string): Block[] {
	const out: Block[] = [];
	for (const raw of text.trim().split(/\n{2,}(?![ \t])/)) {
		const b = raw.trim(), lines = b.split('\n');
		if (!b) continue;
		if (b.startsWith('::figure ')) out.push({ figure: b.slice(9).trim() });
		else if (b.startsWith('::why ')) out.push({ why: b.slice(6).trim().split(' ') });
		else if (b.startsWith('## ')) out.push({ html: `<h2 class="prose">${inline(b.slice(3))}</h2>` });
		else if (b.startsWith('```')) out.push({ html: `<pre class="prose code" tabindex="0">${esc(lines.slice(1, -1).join('\n'))}</pre>` });
		else if (b.startsWith('|')) {
			const rows = lines.map((l) => l.replace(/^\||\|$/g, '').split('|').map((c) => c.trim()));
			const row = (r: string[], t: string) => `<tr>${r.map((c) => `<${t}>${inline(c)}</${t}>`).join('')}</tr>`;
			out.push({ html: `<div class="table"><table><thead>${row(rows[0], 'th')}</thead><tbody>${rows.slice(2).map((r) => row(r, 'td')).join('')}</tbody></table></div>` });
		} else if (/^(- |\d+\. )/.test(b)) {
			const tag = b.startsWith('- ') ? 'ul' : 'ol';
			out.push({ html: `<${tag} class="prose">${lines.map((l) => `<li>${inline(l.replace(/^(- |\d+\. )/, ''))}</li>`).join('')}</${tag}>` });
		} else {
			const css = b.startsWith('**Try:**') ? 'prose try' : /^\*[^*]+\*$/.test(b) ? 'prose aside' : 'prose';
			out.push({ html: `<p class="${css}">${inline(lines.join(' '))}</p>` });
		}
	}
	return out;
}
