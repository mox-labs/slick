<!--
	Steps in any order, and the order their conditions give. This page works that order out; slick doesn't.
	Each order it finds is then given to slick, which checks it and runs it.
-->
<script lang="ts">
	import { check, play } from '../lib/play';
	import { flow, nameOf, parallel, SEND, type Step, step } from '../lib/write';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	import Steps from '../ui/Steps.svelte';
	const job = (name: string, needs: string[], gives: string[]) => step(name, SEND, {}, needs, gives);
	const JOBS: Record<string, [string, Step[]]> = {
		release: ['A release', [job('write', [], ['draft']), job('test', ['draft'], ['tests-pass']), job('approve', ['draft'], ['approved']), job('ship', ['draft', 'tests-pass', 'approved'], ['shipped'])]],
		writers: ['Two writers', [job('ann', [], ['draft']), job('ben', [], ['draft']), job('judge', ['draft'], ['best']), job('send', ['best'], ['sent'])]],
		hole: ['Nobody tests', [job('write', [], ['draft']), job('approve', ['draft'], ['approved']), job('ship', ['draft', 'tests-pass', 'approved'], ['shipped'])]],
		ring: ['Each waits for the other', [job('book-room', ['date-set'], ['room-booked']), job('set-date', ['room-booked'], ['date-set']), job('invite', ['date-set'], ['invited'])]],
		vague: ['Which draft?', [job('write', [], ['draft']), job('test', ['draft'], ['tests-pass']), job('fix', ['draft', 'tests-pass'], ['draft']), job('ship', ['draft', 'tests-pass'], ['shipped'])]]
	};
	let at = $state('release'), told = $state(false), mix = $state([2, 0, 3, 1]);
	const needs = (s: Step) => s.requires ?? [], gives = (s: Step) => s.provides ?? [];
	/** Waves of steps that can start together; those that can never start; and those that can, but in no settled order. */
	function order(all: Step[]) {
		const have = new Set<string>(), met = new Set<Step>(), done = new Set<Step>(), waves: Step[][] = [];
		for (let more = true; more; ) { more = false; for (const s of all) if (!met.has(s) && needs(s).every((n) => have.has(n))) { met.add(s); gives(s).forEach((n) => have.add(n)); more = true; } }
		const before = (s: Step) => all.filter((t) => t !== s && gives(t).some((n) => needs(s).includes(n)));
		for (let wave: Step[]; (wave = all.filter((s) => met.has(s) && !done.has(s) && before(s).every((t) => done.has(t)))).length; ) { waves.push(wave); wave.forEach((s) => done.add(s)); }
		return { waves, never: all.filter((s) => !met.has(s)), knot: all.filter((s) => met.has(s) && !done.has(s)), nobody: [...new Set(all.flatMap(needs))].filter((n) => !all.some((t) => gives(t).includes(n))) };
	}
	const all = $derived(JOBS[at][1]), steps = $derived(mix.filter((i) => i < all.length).map((i) => all[i])), o = $derived(order(steps)), goal = $derived([gives(all.at(-1)!)[0]]);
	const fits = $derived(!o.never.length && !o.knot.length);
	const ran = $derived(fits && !play(flow('example.v1.Ordered', goal, o.waves.map((w, i) => (w.length > 1 ? parallel(`together-${i + 1}`, ...w.map((s) => [s])) : w[0])))).result?.notEstablished.length);
	const refused = $derived(check(flow('example.v1.AsWritten', goal, steps)).problems.length > 0);
	const who = (l: Step[]) => l.map((s) => `<b class="n">${nameOf(s)}</b>`).join(', ');
	const words = $derived<[string, 'good' | 'bad']>(o.nobody.length ? [`<b>A hole.</b> Nobody gives <code>${o.nobody.join('</code>, <code>')}</code>, so ${who(o.never)} can never start.`, 'bad']
		: o.never.length ? [`<b>Nobody can begin.</b> Somebody gives each thing that is needed, and still ${who(o.never)} wait for ever.`, 'bad']
		: o.knot.length ? [`<b>Which draft?</b> ${who(steps.filter((s) => gives(s).includes('draft')))} both give a <code>draft</code>, so ${who(o.knot)} can’t be put in order. Give the mended one its own name.`, 'bad']
		: [`<b>No holes.</b>${o.waves.some((w) => w.length > 1) ? ' And two of these can go at the same time.' : ''}`, 'good']);
	function shuffle() { const was = mix.join(); while (mix.join() === was) mix = [0, 1, 2, 3].map((i) => [Math.random(), i]).sort((a, b) => a[0] - b[0]).map((x) => x[1]); }
</script>

<div class="bar">{#each Object.entries(JOBS) as [k, [title]]}<button aria-pressed={at === k} onclick={() => { at = k; told = false; }}>{title}</button>{/each}<button class="go" onclick={shuffle}>Shuffle</button></div>
<Moving now={[at, mix, told]}>
	<Say html={told ? words[0] : 'Which goes first? Can it work at all?'} tone={told ? words[1] : ''} />
	<div class="two wide">
		<div><h4 class="cap">The steps, in any order</h4><div class="flowcol"><Steps {steps} view={{ missing: !told ? {} : Object.fromEntries(o.never.map((s) => [nameOf(s), needs(s).filter((n) => o.nobody.includes(n))])) }} /></div></div>
		<div><h4 class="cap">The order the conditions give</h4>
			{#if !told}<button class="go" onclick={() => (told = true)}>Work it out</button>{:else}
			<div class="flowcol">{#each o.waves as wave, i}<div class="wave" data-k="w{i}"><span>{i ? 'then' : 'first'}</span>{#each wave as s (nameOf(s))}<b data-k="o:{nameOf(s)}">{nameOf(s)}</b>{/each}</div>{:else}<span class="fine">Nothing can go first.</span>{/each}</div>
			<p class="fine" style="margin-top:16px">{#if ran}slick was given the flow in this order. It passed the check and ran to the end.<br />{/if}Read from top to bottom, as slick does, the list on the left {refused ? 'is refused.' : 'passes.'}</p>{/if}
		</div>
	</div>
</Moving>
