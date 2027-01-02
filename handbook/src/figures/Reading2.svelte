<!-- The check, one step of reading at a time. This page does the reading; the verdict at the end is slick's. -->
<script lang="ts">
	import { INNER } from '../lib/inner';
	import { COMMANDS } from '../lib/parts';
	import { check, esc } from '../lib/play';
	import { bodies, flow, integrate, loop, LOOP, MODEL, nameOf, parallel, PARALLEL, SEND, type Step, step, typeOf } from '../lib/write';
	import Chip from '../ui/Chip.svelte';
	import Moving from '../ui/Moving.svelte';
	import Pick from '../ui/Pick.svelte';
	import Say from '../ui/Say.svelte';
	import Steps from '../ui/Steps.svelte';
	const draft = (n: string, ...needs: string[]) => step(n, MODEL, { prompt: n }, needs, ['draft']);
	const FLOWS = {
		fine: flow('example.v1.Letter', ['sent'], [step('plan', MODEL, {}, [], ['plan']), parallel('writers', [draft('ann', 'plan')], [draft('ben', 'plan')]), loop('improve', 2, step('revise', MODEL, {}, ['draft'], ['draft'])), integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'best'), step('send', SEND, {}, ['best'], ['sent'])]),
		beside: flow('example.v1.Letter', ['sent'], [step('plan', MODEL, {}, [], ['plan']), parallel('writers', [step('ann', MODEL, {}, ['plan'], ['draft', 'ann-done'])], [draft('ben', 'ann-done')]), integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'best'), step('send', SEND, {}, ['best'], ['sent'])]),
		round: flow('example.v1.Letter', ['sent'], [loop('improve', 2, step('write', MODEL, {}, ['comment'], ['draft']), step('criticize', MODEL, {}, ['draft'], ['comment'])), step('send', SEND, {}, ['draft'], ['sent'])]),
		promise: flow('example.v1.Letter', ['sent', 'filed'], [step('plan', MODEL, {}, [], ['plan']), draft('ann', 'plan'), step('send', SEND, {}, ['draft'], ['sent'])])
	};
	type Line = { at: string; have: string[]; says: string; lacks?: string[]; fresh?: string[] };
	function read(steps: Step[], have: string[], out: Line[]): string[] {
		const code = (l: string[]) => `<code>${l.join('</code>, <code>')}</code>`;
		for (const s of steps) {
			const at = nameOf(s), type = typeOf(s);
			if (type === PARALLEL) {
				out.push({ at, have, says: `<b class="n">${at}</b> is a Parallel. Each branch will begin with this list.` });
				const ends = bodies(s).slice(1).map((b) => read(b, have, out)), all = [...new Set(ends.flat())];
				out.push({ at, have: all, fresh: all.filter((n) => !have.includes(n)), says: 'Both branches have ended. What they gave is there now.' });
				have = all;
			} else if (type === LOOP) {
				out.push({ at, have, says: `<b class="n">${at}</b> is a Loop. Reading its first round is enough.` });
				have = read(bodies(s)[0], have, out);
			} else {
				const needs = [...(COMMANDS[type]?.requires ?? []), ...(s.requires ?? [])], lacks = needs.filter((n) => !have.includes(n)), fresh = [...(INNER[type]?.spec.provides ?? []), ...(s.provides ?? [])].filter((n) => !have.includes(n));
				out.push({ at, have, lacks, says: lacks.length ? `<b>A hole.</b> <b class="n">${at}</b> needs ${code(lacks)}, and it isn’t on the list.` : needs.length ? `<b class="n">${at}</b> needs ${code(needs)}. It is on the list.` : `<b class="n">${at}</b> needs nothing.` });
				have = [...have, ...fresh];
				if (fresh.length) out.push({ at, have, fresh, says: `<b class="n">${at}</b> gives ${code(fresh)}.` });
			}
		}
		return have;
	}
	let which = $state<keyof typeof FLOWS>('fine'), t = $state(0);
	const f = $derived(FLOWS[which]);
	const lines = $derived.by(() => {
		const out: Line[] = [{ at: '', have: [], says: 'The list is empty. The reading starts at the top.' }];
		const have = read(f.spec.steps, [], out), problems = check(f).problems;
		out.push({ at: '', have, lacks: f.spec.provides.filter((n) => !have.includes(n)), says: problems.length ? `<b>slick refuses it.</b> ${problems.map((p) => esc(p.message)).join(' ')}` : `<b>slick passes it.</b> What the flow promises is on the list.` });
		return out;
	});
	const now = $derived(lines[Math.min(t, lines.length - 1)]), end = $derived(t >= lines.length - 1);
	const missing = $derived(Object.fromEntries(lines.slice(0, t + 1).filter((l) => l.at && l.lacks?.length).map((l) => [l.at, l.lacks!])));
</script>

<Pick bind:value={which} onpick={() => (t = 0)} options={[['fine', 'A flow that works'], ['beside', 'ben waits for ann'], ['round', 'A round needs its own end'], ['promise', 'A promise too many']]} />
<Moving now={[which, t]}>
	<Say html={now.says} tone={now.lacks?.length || (end && /refuses/.test(now.says)) ? 'bad' : end ? 'good' : ''} />
	<div class="two wide">
		<div class="flowcol"><Steps steps={f.spec.steps} view={{ focus: now.at, missing }} /></div>
		<div class="board"><h4>There by now</h4><div class="list">{#each now.have as n (n)}<Chip name={n} k="have:{n}" by={now.at} tone={now.fresh?.includes(n) ? 'lit' : ''} />{:else}<span class="fine">Nothing.</span>{/each}</div>
			{#if end}<h4 style="margin-top:14px">Promised</h4><div class="list">{#each f.spec.provides as n}<Chip name={n} tone={now.have.includes(n) ? 'ok' : 'no'} />{/each}</div>{/if}</div>
	</div>
</Moving>
<div class="bar steps"><button disabled={!t} onclick={() => (t = Math.min(t, lines.length - 1) - 1)}>Back</button><button class="go" disabled={end} onclick={() => t++}>Next</button><button class="plain" onclick={() => (t = end ? 0 : lines.length - 1)}>{end ? 'From the top' : 'To the end'}</button><span class="fine">{Math.min(t, lines.length - 1) + 1} of {lines.length}</span></div>
