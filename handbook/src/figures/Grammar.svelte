<!-- A flow built one rule at a time. slick checks it after every press, and runs it when it passes. -->
<script lang="ts">
	import { esc, play } from '../lib/play';
	import { ALL, flow, integrate, loop, MODEL, nameOf, parallel, type Step, step, typeOf, INTEGRATE, bodies } from '../lib/write';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	import Steps from '../ui/Steps.svelte';
	let n = 1;
	const write = () => step(`write-${n++}`, MODEL, { prompt: 'a draft' }, [], ['draft']);
	let past = $state.raw<Step[][]>([[write()]]);
	const steps = $derived(past.at(-1)!), last = $derived(steps.at(-1));
	const put = (next: Step[]) => (past = [...past, next]);
	const size = (l: Step[]): number => l.reduce((a, s) => a + 1 + bodies(s).reduce((b, x) => b + size(x), 0), 0);
	const full = $derived(size(steps) > 9);
	const gives = $derived(steps.some((s) => typeOf(s) === INTEGRATE) ? 'best' : 'draft');
	const r = $derived(play(flow('example.v1.Built', [gives], steps)));
	/** The flow read as the grammar reads it. */
	const spell = (l: Step[]): string => l.map((s) => { const b = bodies(s); return b.length > 1 ? `Parallel( ${b.slice(1).map(spell).join(' | ')} )` : b[0].length ? `Loop ${s.config.typedConfig.rounds}( ${spell(b[0])} )` : typeOf(s) === INTEGRATE ? 'Integrate' : nameOf(s); }).join(' ; ');
	const calls = $derived(r.moments.reduce((a, m) => a + (m.how === 'due' ? m.due.length : 0), 0));
</script>

<div class="bar">
	<button disabled={full} onclick={() => put([...steps, write()])}>and then a step</button>
	<button disabled={full || !last} onclick={() => put([...steps.slice(0, -1), parallel(`side-${n++}`, [last!], [write()])])}>next to it, another</button>
	<button disabled={full || !last} onclick={() => put([...steps.slice(0, -1), loop(`again-${n++}`, 2, last!)])}>go round it twice</button>
	<button disabled={full || !last} onclick={() => put([...steps, integrate(`gather-${n++}`, ALL, 'draft', 'best')])}>bring together</button>
	<button class="plain" disabled={past.length < 2} onclick={() => (past = past.slice(0, -1))}>Undo</button>
</div>
<Moving now={past}>
	<Say html={r.problems.length ? `<b>It can be written, and it isn’t valid.</b> ${r.problems.map((p) => esc(p.message)).join(' ')}` : `<b>A valid flow.</b> A run of it calls ${calls} ${calls === 1 ? 'part' : 'parts'} and then ends.`} tone={r.problems.length ? 'bad' : 'good'} />
	<pre>{spell(steps)}</pre>
	<div class="flowcol"><Steps {steps} view={{ missing: Object.fromEntries(r.problems.map((p) => [p.step, p.names])) }} /></div>
</Moving>

<style>pre { white-space: pre-wrap; margin-bottom: 14px; }</style>
