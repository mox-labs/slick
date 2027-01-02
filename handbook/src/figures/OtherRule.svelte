<!-- One flow under slick's rule and under another one that sounds just as good. slick runs the left side, and the right is pretended. -->
<script lang="ts">
	import { OPEN, ROWS, STALE } from '../lib/digest';
	import { play } from '../lib/play';
	import { pretend, type Rule } from '../lib/pretend';
	import { inline } from '../lib/text';
	import { flow, loop, MODEL, parallel, QUERY, SEND, step, type Step, SURVEY } from '../lib/write';
	import Pick from '../ui/Pick.svelte';
	import Steps from '../ui/Steps.svelte';
	const snapshot = step('survey', SURVEY), open = (requires: string[] = [], more = {}) => step('open-issues', QUERY, { where: 'open', ...more }, requires, [OPEN]);
	const write = (name: string, requires: string[], gives: string, more = {}) => step(name, MODEL, { prompt: name, ...more }, requires, [gives]);
	type Case = { title: string; rule: string; other: string; steps: Step[]; gives: string; here: string; there: string };
	const CASES: Record<Rule, Case> = {
		replace: {
			title: 'A step may ask for less than its part', rule: 'What a step asks for is added to what its part asks for.', other: 'What a step asks for replaces what its part asks for.',
			steps: [write('say-yes', [], 'approved'), open(['approved'])], gives: OPEN,
			here: '**Refused, before anything ran.** Somebody took the snapshot out of this flow, and the query still needs one.',
			there: '**The check passed, and the query crashed.** It was asked to wait for a yes. That it can’t work without a snapshot had been struck out.'
		},
		early: {
			title: 'A Loop may stop early', rule: 'A Loop goes round as often as it says.', other: 'A Loop stops as soon as there is a draft.',
			steps: [loop('improve', 3, write('write', [], 'draft'), write('review', ['draft'], 'reviewed')), step('send', SEND, {}, ['draft', 'reviewed'], ['sent'])], gives: 'sent',
			here: '**Sent, after three rounds.** Each draft had its review.',
			there: '**The check passed, and nothing was sent.** There was a draft, so the round was cut short before the review. No step failed, so nothing explains it.'
		},
		half: {
			title: 'Keep what a failed step wrote', rule: 'A step that fails leaves nothing.', other: 'A step that fails leaves what it had so far.',
			steps: [snapshot, open(), step('stale-issues', QUERY, { where: 'forgotten', fail: true }, [], [STALE]), write('digest', [OPEN, STALE], 'digest-written')], gives: 'digest-written',
			here: '**No digest, and `stale-issues` is to blame.** It crashed after its first row, and that row was not taken for the whole.',
			there: '**A digest, and it is wrong.** The query wrote one row and crashed. That was enough to set `stale-issues-selected`, so the digest speaks of one forgotten issue.'
		},
		erase: {
			title: 'Clear away what is no longer needed', rule: 'The record only grows.', other: 'A step may take things off the record.',
			steps: [snapshot, step('tidy-up', MODEL, { prompt: 'tidy up', erases: 'recon.v1.SurveyDocument' }), open()], gives: OPEN,
			here: '**The query had its snapshot.** `tidy-up` can write that it is done with something. It can’t take it away.',
			there: '**The check passed, and the query was passed over.** The snapshot was made, so the check counted on it. By the time it was needed it was gone.'
		},
		peek: {
			title: 'Let a branch use what is there', rule: 'A branch sees only what was there before the Parallel.', other: 'A branch may use what its neighbours have made by its turn, and the check counts on it.',
			steps: [parallel('writers', [write('ann', [], 'draft')], [write('ben', ['draft'], 'answer')])], gives: 'answer',
			here: '**Refused, before anything ran.** ben needs a draft, and nobody side by side with ann can count on one.',
			there: '**The check passed, and ben was passed over.** ann was slow today. Yesterday ann was quick, and it worked.'
		}
	};
	let at = $state<Rule>('early'), ran = $state(false);
	const c = $derived(CASES[at]), f = $derived(flow('example.v1.Rule', [c.gives], c.steps)), mine = $derived(play(f)), other = $derived(pretend(c.steps, at));
	const missing = $derived(Object.fromEntries(mine.problems.filter((p) => p.step).map((p) => [p.step, p.names]))), good = $derived(at === 'half' ? '' : 'good');
</script>

<Pick bind:value={at} onpick={() => (ran = false)} options={Object.entries(CASES).map(([k, x]) => [k as Rule, x.title])} />
<div class="two">
	<section><h4 class="cap">slick’s rule</h4><p class="rule">{c.rule}</p>
		<div class="flowcol"><Steps steps={c.steps} view={ran ? { marks: mine.moments.at(-1)!.marks, missing } : {}} /></div>
		{#if ran}<p class="say {good}" aria-live="polite">{@html inline(c.here)}</p>{/if}</section>
	<section><h4 class="cap">The other rule</h4><p class="rule">{c.other}</p>
		<div class="flowcol"><Steps steps={c.steps} view={{ marks: ran ? other : {}, stated: at === 'replace' }} /></div>
		{#if ran}<p class="say bad" aria-live="polite">{@html inline(c.there)}</p>{/if}</section>
</div>
<div class="bar"><button class="go" onclick={() => (ran = !ran)}>{ran ? 'Start over' : 'Check and run both'}</button></div>
<p class="fine" style="margin:14px 0 0">slick checks and runs the left side. The right side, its check included, is worked out by this page, because slick has no such rule.</p>

<style>
	section { display: flex; flex-direction: column; gap: 12px; }
	section > * { margin: 0; }
	.rule { font: 700 19px/1.25 Alegreya, Georgia, serif; min-height: 2.5em; }
	@media (max-width: 560px) { .rule { min-height: 0; } }
</style>
