<!-- Every piece of slick in one picture. Follow one digest through it, or tap a piece to see what it has to do with the others. -->
<script lang="ts">
	import { ask } from '../lib/glossary.svelte';
	import { inline } from '../lib/text';
	const ROWS: [string, string[]][] = [
		['Somebody makes a part', ['Component', 'Type', 'Manifest']], ['Somebody writes a flow', ['Config', 'Condition', 'Step', 'Combinator', 'Flow']],
		['Before it runs', ['Registry', 'Check']], ['While it runs', ['Host', 'Kernel', 'Frame', 'Construct', 'Timeout']], ['Between runs', ['Channel', 'About', 'Circuit', 'Monitor']]
	];
	/** What one piece has to do with another: from, to, and the sentence. */
	const TIES: [string, string, string][] = [
		['Manifest', 'Component', 'A [[manifest]] says what a [[component]] is, needs and gives.'], ['Manifest', 'Type', 'It names each kind of data by its [[type]].'],
		['Config', 'Component', 'A [[config]] says what you want from a [[component]] this time.'], ['Step', 'Config', 'A [[step]] is one use, with one [[config]].'],
		['Step', 'Condition', 'A [[step]] says which [[conditions|condition]] it waits for, and which hold when it is done.'], ['Combinator', 'Step', 'A [[combinator]] holds [[steps|step]] together: side by side, in rounds, or with their results brought together.'],
		['Flow', 'Step', 'A [[flow]] is a list of [[steps|step]] and a promise.'], ['Flow', 'Component', 'A [[flow]] can be a step of another flow, as a [[component]] can.'],
		['Registry', 'Manifest', 'One [[registry]] finds a part by its description.'], ['Registry', 'Config', 'The other turns a [[config]] into the function that does the work.'],
		['Check', 'Flow', 'The [[check]] reads a [[flow]] and looks for holes.'], ['Check', 'Manifest', 'It reads the [[manifests|manifest]] to know what each part needs and gives.'],
		['Kernel', 'Check', 'The [[kernel]] does the [[check]].'], ['Kernel', 'Host', 'The [[kernel]] tells the [[host]] which step is due, and what to hand it.'],
		['Host', 'Component', 'The [[host]] calls the [[component]], and hands back what came of it.'], ['Frame', 'Construct', 'Each thing that was made is a [[frame]] on the [[Construct]].'],
		['Frame', 'Condition', 'When a step is done, each of its [[conditions|condition]] becomes a [[frame]].'], ['Host', 'Timeout', 'The [[host]] has the clock, and decides when to stop waiting.'],
		['Circuit', 'Flow', 'A [[flow]] kept open on a channel is a [[circuit]].'], ['Circuit', 'Construct', 'Each run it makes has its own [[Construct]].'],
		['Channel', 'Circuit', 'What one [[circuit]] leaves on the [[channel]] can start another.'], ['Channel', 'About', 'Each entry on the [[channel]] says what it is [[about]].'],
		['Monitor', 'Component', 'A [[monitor]] is a [[component]] that says when something holds.'], ['Monitor', 'Circuit', 'What a [[monitor]] says can start a [[circuit]].']
	];
	const WALK: [string[], string][] = [
		[['Component', 'Type', 'Manifest'], 'Somebody has made a part that answers questions about issues, and written down what it needs and gives.'],
		[['Registry', 'Manifest'], 'You are after a Monday digest. You search for parts by what they do, and find this one.'],
		[['Flow', 'Step', 'Config', 'Condition'], 'You write four steps. Two use the same part with different configs, and each says what its rows are.'],
		[['Check', 'Flow', 'Manifest'], 'The check goes through it. Is everything there when it is needed? It is.'],
		[['Kernel', 'Host', 'Step'], 'It runs. The program asks the kernel what is due, and gets a step and what to hand it.'],
		[['Host', 'Component', 'Frame', 'Construct'], 'The part does its work. What it gave goes on the record, and the step’s condition with it.'],
		[['Channel', 'About', 'Frame'], 'The digest is written. It goes on the channel, and says which request it is about.'],
		[['Monitor', 'Circuit', 'Channel'], 'Another flow was waiting for a digest. Its monitor finds it short enough, and says so.'],
		[['Circuit', 'Channel', 'About'], 'Now there is a digest, and a yes to that digest. The flow that publishes has what it needs, and starts.']
	];
	let at = $state(-1), tapped = $state('');
	const ties = $derived(TIES.filter((t) => tapped && t.slice(0, 2).includes(tapped))), lit = $derived(new Set(tapped ? ties.flatMap((t) => t.slice(0, 2)) : (WALK[at]?.[0] ?? [])));
	const go = (n: number) => { tapped = ''; at = n; };
	function term(e: MouseEvent) { const t = (e.target as HTMLElement).closest<HTMLElement>('[data-term]'); if (t) { e.stopPropagation(); ask(t.dataset.term!, t); } }
</script>

<div class="map">{#each ROWS as [title, pieces]}<section><h4 class="cap">{title}</h4><div>{#each pieces as p}<button class:lit={lit.has(p)} aria-pressed={tapped === p} onclick={() => { tapped = tapped === p ? '' : p; at = -1; }}>{p}</button>{/each}</div></section>{/each}</div>
<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div class="tell" aria-live="polite" onclick={term}>
	{#if tapped}<ul>{#each ties as t}<li>{@html inline(t[2])}</li>{/each}</ul>
	{:else if at >= 0}<p>{WALK[at][1]}</p>
	{:else}<p>Tap a piece to see what it has to do with the others. Or follow one digest from the first part to the last yes.</p>{/if}
</div>
<div class="bar"><button class="go" disabled={at === WALK.length - 1} onclick={() => go(at + 1)}>{at < 0 ? 'Follow a digest' : 'Next'}</button><button disabled={at < 0} onclick={() => go(at - 1)}>Back</button>{#if at >= 0}<span class="fine">{at + 1} of {WALK.length}</span>{/if}</div>
<p class="fine" style="margin:14px 0 0">A drawing. slick is running in <a href="#monday-again">Monday, all of it</a>.</p>

<style>
	.map { display: grid; gap: 12px; }
	section { display: grid; grid-template-columns: 170px minmax(0, 1fr); gap: 4px 16px; align-items: center; border-bottom: 1px solid var(--line); padding-bottom: 12px; }
	section h4 { margin: 0; }
	section div { display: flex; flex-wrap: wrap; gap: 8px; }
	section button { transition: background 0.3s, border-color 0.3s, color 0.3s; }
	.lit:not([aria-pressed='true']) { border-color: var(--touch); background: var(--touchw); color: var(--touch); }
	.tell { min-height: 9.5em; padding: 16px 0 4px; }
	.tell p, .tell ul { margin: 0; max-width: 640px; } ul { padding-left: 20px; } li + li { margin-top: 4px; }
	a { color: var(--touch); }
	@media (max-width: 600px) { section { grid-template-columns: minmax(0, 1fr); } }
</style>
