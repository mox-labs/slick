<!--
	A flow and its run on slick, one moment at a time: the steps on the left, the Construct on the right,
	and below them the document, a program that runs it, and the Construct as slick gives it back.
-->
<script lang="ts">
	import type { Snippet } from 'svelte';
	import { calm } from '../lib/motion';
	import { esc, type Moment, play, type Played, short } from '../lib/play';
	import { pretty, program } from '../lib/program';
	import { type Flow, LOOP, nameOf, typeOf, walk } from '../lib/write';
	import { INNER } from '../lib/inner';
	import Moving from './Moving.svelte';
	import Record from './Record.svelte';
	import Say from './Say.svelte';
	import Steps from './Steps.svelte';
	import More from './More.svelte';
	type Line = [string, '' | 'good' | 'bad'];
	let { flow, line, controls, after, quiet = true, focus = '', folded = false, flat = false, code = true, fromStart = false, title = 'The Construct' }: {
		flow: Flow;
		/** What to say about a moment, when the usual words are not enough. */
		line?: (m: Moment, r: Played) => Line | undefined;
		controls?: Snippet; after?: Snippet<[Moment, Played]>;
		quiet?: boolean; focus?: string; folded?: boolean; flat?: boolean; code?: boolean; title?: string;
		/** Open before the run and not after it, for a figure that asks for a guess. */
		fromStart?: boolean;
	} = $props();
	const text = $derived(JSON.stringify(flow));
	const run = $derived(play(JSON.parse(text) as Flow));
	// A flow is shown played to its end unless the figure asks for a guess, so that a reader who touches nothing still sees what came of it.
	let at = $state<{ run: Played; t: number }>();
	const end = $derived(run.moments.length - 1), t = $derived(at?.run === run ? at.t : fromStart ? 0 : end), m = $derived(run.moments[t]);
	const refused = $derived(run.problems.length > 0);
	let timer = $state<ReturnType<typeof setInterval>>();
	const go = (n: number) => (at = { run, t: Math.max(0, Math.min(end, n)) });
	const halt = () => { clearInterval(timer); timer = undefined; };
	$effect(() => { text; return halt; });
	function toggle() {
		if (timer) return halt();
		if (t >= end) go(0);
		timer = setInterval(() => { go(t + 1); if (t >= end) halt(); }, calm ? 1400 : 1100);
	}
	const loops = $derived([...walk(flow.spec.steps), ...Object.values(INNER).flatMap((f) => walk(f.spec.steps))].filter((s) => typeOf(s) === LOOP).map(nameOf));
	const missing = $derived(Object.fromEntries(run.problems.map((p) => [p.step, p.names])));
	const who = (l: string[]) => `<b class="n">${l.join('</b>, <b class="n">')}</b>`;
	const usual = (m: Moment): Line => {
		if (refused) return [`<b>Refused before running.</b> ${run.problems.map((p) => esc(p.message)).join(' ')}`, 'bad'];
		if (m.how === 'start') return ['Nothing has run yet.', ''];
		if (m.how === 'due') return [`${who(m.due.map((d) => d.step.config.name))} ${m.due.length > 1 ? 'are due at the same time' : 'is due'}. ${m.due.some((d) => d.frames.length) ? 'What is handed over is lit.' : 'Nothing is handed over.'}`, ''];
		if (m.how === 'done') return m.lost.length ? [`<b>${m.lost.map((l) => l.name).join(', ')}</b> failed and was given up on. ${m.due.length > m.lost.length ? 'The rest is on the Construct.' : 'Nothing is added.'}`, 'bad'] : ['What came back is on the Construct.', ''];
		if (m.how === 'own') return [`${who([m.by!])} is slick’s own work. No component is called.`, ''];
		const lacks = run.result!.notEstablished;
		return lacks.length ? [`<b>The run is over.</b> Missing: ${lacks.map((n) => `<code>${short(n)}</code>`).join(' and ')}.`, 'bad'] : ['<b>The run is over,</b> and the flow gave what it promised.', 'good'];
	};
</script>

{#snippet moment(m: Moment)}
	{@const said = line?.(m, run) ?? usual(m)}
	<Say html={said[0]} tone={said[1]} />
	<div class="two wide">
		<div class="flowcol"><Steps steps={flow.spec.steps} view={{ marks: m.marks, round: m.round, missing, quiet, focus, folded }} /></div>
		<div>
			<div class="board rec">
				<h4>{title}</h4>
				{#if m.construct.parts?.length}<Record construct={m.construct} lit={m.lit} won={m.how === 'end' ? flow.spec.provides : []} {loops} {quiet} {flat} />{:else}<span class="fine">{refused ? 'Nothing ran.' : 'Nothing yet.'}</span>{/if}
			</div>
			{@render after?.(m, run)}
		</div>
	</div>
{/snippet}

{@render controls?.()}
<!-- Every moment of the run lies unseen under the one that shows, so the tallest sets the height and nothing below moves. -->
<div class="hold">
	<Moving now={m}>{@render moment(m)}</Moving>
	{#each run.moments as other}<div class="unseen" inert aria-hidden="true">{@render moment(other)}</div>{/each}
</div>
{#if !refused}
	<div class="bar steps">
		<button class="go" onclick={toggle}>{timer ? 'Pause' : t >= end ? 'Play' : 'Go on'}</button>
		<button onclick={() => { halt(); go(t - 1); }} disabled={!t}>Back</button>
		<button onclick={() => { halt(); go(t + 1); }} disabled={t >= end}>Next</button>
		<input class="scrub" type="range" min="0" max={end} value={t} aria-label="Moment in the run" oninput={(e) => { halt(); go(+e.currentTarget.value); }} />
	</div>
{/if}
{#if code}
	<More title="The flow, as slick reads it" text={() => pretty(flow)} />
	{#if !refused}
		<More title="A TypeScript program that runs it" text={() => program(flow)} />
		<More title="The Construct, as slick gives it back" text={() => pretty(run.result!.construct)} />
	{/if}
{/if}

<style>
	.hold { display: grid; }
	.hold > :global(*) { grid-area: 1 / 1; min-width: 0; }
	.unseen { visibility: hidden; }
	.scrub { flex: 1 1 120px; width: auto; }
</style>
