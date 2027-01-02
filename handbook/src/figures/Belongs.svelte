<!--
	Two drafts, and reviews about one, both or none of them. slick's own channel says what `publish` can start on.
	Beside it this page plays the rule that first comes to mind: a review goes with the newest draft.
-->
<script lang="ts">
	import type { Entry, Work } from 'slickit';
	import { Live } from '../lib/live';
	import { flow, SEND, step } from '../lib/write';
	import Card from '../ui/Card.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	const publish = flow('example.v1.Publish', ['published'], [step('publish', SEND, {}, ['drafted', 'reviewed'], ['published'])], { requires: ['drafted', 'reviewed'] });
	let live: Live;
	let entries = $state.raw<Entry[]>([]), waiting = $state.raw<Work[]>([]), note = $state<[string, '' | 'good' | 'bad']>(['', '']), newer = $state(false);
	const look = () => { entries = live.entries; waiting = live.waiting; };
	function start() { live = new Live({ publish }); live.post('ann', 'drafted', 'draft 1'); live.post('ben', 'drafted', 'draft 2'); newer = false; note = ['Two drafts, by two people. Nobody has reviewed them.', '']; look(); }
	function review(about: number[], words: string) {
		const before = live.waiting.length;
		live.post('you', 'reviewed', `a review of ${words}`, about);
		look();
		const fresh = waiting.slice(before).map((x) => x.given[0] + 1);
		note = fresh.length ? [`<b class="n">publish</b> can start on ${fresh.length > 1 ? 'drafts' : 'draft'} ${fresh.join(' and ')}.`, 'good'] : ['<b>Nothing can start.</b> The review doesn’t lead to any draft.', 'bad'];
	}
	function replace() { live.post('ann', 'drafted', 'draft 1, mended', [0]); newer = true; look(); note = ['Entry ' + entries.length + ' is a newer version of draft 1, which the dashed line says. Nothing passes along it: a review of one is not a review of the other.', '']; }
	/** What the plain rule would send: each time a draft or a review arrives, the newest of both. */
	const plain = $derived.by(() => {
		const out: { draft: number; review: number; wrong: boolean }[] = [];
		entries.forEach((_, i) => {
			const draft = entries.findLastIndex((e, j) => j <= i && e.name === 'drafted'), review = entries.findLastIndex((e, j) => j <= i && e.name === 'reviewed');
			if (draft >= 0 && review >= 0 && Math.max(draft, review) === i) out.push({ draft, review, wrong: !entries[review].about.includes(draft) });
		});
		return out;
	});
	const fresh = $derived(entries.findIndex((e) => e.name === 'drafted' && e.about.length));

	start();
</script>

<div class="bar"><span>Review</span><button onclick={() => review([0], 'draft 1')}>draft 1</button><button onclick={() => review([1], 'draft 2')}>draft 2</button><button onclick={() => review([0, 1], 'both')}>both</button><button onclick={() => review([], 'something')}>nothing in particular</button>{#if newer}<button onclick={() => review([fresh], 'the mended draft')}>the mended draft</button>{/if}</div>
<div class="bar"><button disabled={newer} onclick={replace}>ann mends draft 1</button><button class="plain" onclick={start}>Start over</button></div>
<Moving now={entries}>
	<Say html={note[0]} tone={note[1]} />
	<div class="two wide">
		<div class="chain"><svg viewBox="0 0 320 {Math.max(3, entries.length) * 52}" role="img" aria-label="Each entry on the channel, with a line to the entries it is about">
			{#each entries as e, i (e.sequence)}{#each e.about as a}<path class:newer={entries[a].name === e.name} pathLength={entries[a].name === e.name ? undefined : 1} d="M26 {i * 52 + 26}C{-10 - (i - a) * 4} {i * 52 + 6} {-10 - (i - a) * 4} {a * 52 + 46} 26 {a * 52 + 26}" transform="translate(40 0)" />{/each}{/each}
			{#each entries as e, i (e.sequence)}<g class={e.name}><circle cx="66" cy={i * 52 + 26} r="15" /><text x="66" y={i * 52 + 31} text-anchor="middle" class="num">{i + 1}</text><text x="92" y={i * 52 + 23}>{(e.value as any).value.says}</text><text x="92" y={i * 52 + 41} class="by">by {e.author}{e.about.length ? `, about ${e.about.map((n) => n + 1).join(' and ')}` : e.name === 'reviewed' ? ', about nothing' : ''}</text></g>{/each}
		</svg></div>
		<div><Card name="publish" right="{waiting.length} waiting" needs={['drafted', 'reviewed']} gives={['published']} />
			<div class="rules"><div><h4 class="cap">slick starts it on</h4>{#each waiting as x}<p class="set" data-k="w{x.given.join()}">entries <b>{x.given.map((n) => n + 1).join(' and ')}</b></p>{:else}<p class="fine">nothing yet</p>{/each}</div><div><h4 class="cap">“The newest of each” would</h4>{#each plain as p}<p class="set" class:wrong={p.wrong} data-k="n{p.draft},{p.review}">entries <b>{p.draft + 1} and {p.review + 1}</b>{#if p.wrong}<small>nobody reviewed {p.draft + 1}</small>{/if}</p>{:else}<p class="fine">nothing yet</p>{/each}</div></div></div>
	</div>
</Moving>

<style>
	.chain { background: var(--card); border: 1px solid var(--line); border-radius: 9px; padding: 8px; min-width: 0; }
	svg { width: 100%; height: auto; display: block; }
	path { fill: none; stroke: var(--touch); stroke-width: 2.5; stroke-dasharray: 1; animation: draw 0.7s both; }
	.newer { stroke: var(--quiet); stroke-dasharray: 5 5; animation: none; }
	@keyframes draw { from { stroke-dashoffset: 1; } }
	text { font: 15px 'Atkinson Hyperlegible', sans-serif; fill: var(--ink); }
	.by { font-size: 13px; fill: var(--quiet); }
	circle { fill: var(--ink); } .reviewed circle { fill: var(--touch); }
	.num { fill: var(--bg); font-weight: 700; }
	.rules { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; margin-top: 16px; }
	.wrong.set { background: var(--badw); }
	.set small { display: block; color: var(--bad); }
	.set { margin: 6px 0; padding: 8px 12px; background: var(--goodw); border-radius: 7px; }
</style>
