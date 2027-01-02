<!-- A critic and a writer who feed each other, on slick's own channel. -->
<script lang="ts">
	import type { Entry } from 'slickit';
	import { Live } from '../lib/live';
	import { wait } from '../lib/motion';
	import { flow, step } from '../lib/write';
	import Card from '../ui/Card.svelte';
	import Log from '../ui/Log.svelte';
	import Moving from '../ui/Moving.svelte';
	import Pick from '../ui/Pick.svelte';
	import Say from '../ui/Say.svelte';
	const MOST = 10, COMMENT = 'mock.v1.Comment';
	let happyWith = $state(3), entries = $state.raw<Entry[]>([]), lit = $state<number[]>([]), busy = $state(''), runs = $state(0), due = $state(''), going = $state(false);
	let live: Live, token = 0;
	const flows = () => ({
		criticize: flow('example.v1.Criticize', [COMMENT], [step('criticize', 'mock.v1.CriticConfig', { happyWith }, ['drafted'])], { requires: ['drafted'] }),
		revise: flow('example.v1.Revise', ['drafted'], [step('revise', 'mock.v1.ReviseConfig', {}, [COMMENT], ['drafted'])], { requires: [COMMENT] })
	});
	let circle = $state<string[]>([]);
	function start() { token++; going = false; live = new Live(flows()); circle = live.channel.circular; live.post('you', 'drafted', 'draft 1'); entries = live.entries; lit = [0]; busy = ''; runs = 0; due = live.waiting[0]?.flow ?? ''; }
	function next() { const work = live.waiting[0]; if (!work || runs >= MOST) return; live.run(work); entries = live.entries; lit = entries.length - 1 > work.given[0] ? [...work.given, entries.length - 1] : work.given; busy = work.flow; runs++; due = live.waiting[0]?.flow ?? ''; }
	async function go() { const my = ++token; going = true; while (due && runs < MOST) { next(); await wait(650); if (my !== token) return; } going = false; }
	const words = $derived<[string, '' | 'good' | 'bad']>(!runs ? [`slick has noticed that <b class="n">${circle.join('</b> and <b class="n">')}</b> feed each other, so this may not stop by itself.`, '']
		: !due ? [`<b>At rest.</b> The critic had nothing to say about draft ${happyWith}, so nobody has a reason to start. ${runs} runs.`, 'good']
		: runs >= MOST ? [`<b>Stopped after ${MOST} runs.</b> That was this page’s limit. slick would have gone on.`, 'bad'] : [`<b class="n">${busy}</b> made one run. Now <b class="n">${due}</b> has a reason to start.`, '']);
	start();
</script>

<Pick bind:value={happyWith} onpick={start} options={[[3, 'Satisfied with draft 3'], [999, 'Never satisfied']]} />
<div class="bar"><button class="go" disabled={going || !due || runs >= MOST} onclick={go}>Let it go</button><button disabled={going || !due || runs >= MOST} onclick={next}>One run</button><button class="plain" onclick={start}>Start over</button></div>
<Moving now={entries}>
	<Say html={words[0]} tone={words[1]} />
	<div class="two wide">
		<div class="ring"><Card name="criticize" state={busy === 'criticize' ? 'now' : ''} right={due === 'criticize' ? 'has work' : ''} needs={['drafted']} gives={[COMMENT]} />
			<svg viewBox="0 0 60 44" aria-hidden="true"><path d="M18 2V38M18 38l-7-9M18 38l7-9" class:on={due === 'revise'} /><path d="M42 42V6M42 6l-7 9M42 6l7 9" class:on={due === 'criticize'} /></svg>
			<Card name="revise" state={busy === 'revise' ? 'now' : ''} right={due === 'revise' ? 'has work' : ''} needs={[COMMENT]} gives={['drafted']} /></div>
		<div><Log {entries} {lit} last={8} /></div>
	</div>
</Moving>

<style>
	svg { display: block; width: 60px; height: 44px; margin: 6px auto; }
	path { fill: none; stroke: var(--line); stroke-width: 4; stroke-linecap: round; transition: stroke 0.3s; }
	path.on { stroke: var(--touch); }
</style>
