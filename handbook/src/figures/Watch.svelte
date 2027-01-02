<!-- A monitor and a repair on slick's own channel. Only a slow measurement wakes the repair. -->
<script lang="ts">
	import type { Entry } from 'slickit';
	import { Live } from '../lib/live';
	import { data } from '../lib/say';
	import { flow, SEND, step } from '../lib/write';
	import Card from '../ui/Card.svelte';
	import Log from '../ui/Log.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	const SLOW = 'mock.v1.TooSlow';
	const FLOWS = {
		watch: flow('example.v1.Watch', [SLOW], [step('watch', 'mock.v1.WatchConfig', { limit: 5 }, ['measured'])], { requires: ['measured'] }),
		repair: flow('example.v1.Repair', ['repaired'], [step('repair', SEND, {}, [SLOW], ['repaired'])], { requires: [SLOW] })
	};
	let live: Live;
	let entries = $state.raw<Entry[]>([]), lit = $state<number[]>([]), busy = $state<string[]>([]), note = $state<[string, '' | 'good' | 'bad']>(['', '']);
	function start() { live = new Live(FLOWS); entries = []; lit = []; busy = []; note = ['Nothing has been measured yet. Both flows are waiting.', '']; }
	function measure(seconds: number) {
		const from = live.post('you', 'measured', `${seconds} s`), ran: string[] = [];
		for (let work = live.waiting[0]; work; work = live.waiting[0]) { ran.push(work.flow); live.run(work, work.flow === 'repair' ? () => [data('mock.v1.Receipt', 'made it faster')] : undefined); }
		entries = live.entries; lit = entries.slice(from).map((e) => e.sequence); busy = ran;
		note = ran.includes('repair') ? [`${seconds} seconds. <b class="n">watch</b> said <code>TooSlow</code>, and that started <b class="n">repair</b>.`, 'bad'] : [`${seconds} seconds. <b class="n">watch</b> looked, and had nothing to say. <b class="n">repair</b> is still waiting.`, 'good'];
	}
	start();
</script>

<div class="bar">{#each [2, 4, 9] as s}<button onclick={() => measure(s)}>{s === 2 ? 'The page took' : 'It took'} {s} s</button>{/each}<button class="plain" onclick={start}>Start over</button></div>
<Moving now={entries}>
	<Say html={note[0]} tone={note[1]} />
	<div class="two wide">
		<div class="flowcol">{#each Object.entries(FLOWS) as [n, f]}<Card name={n} note={n === 'watch' ? '5 seconds allowed' : ''} right={busy.includes(n) ? 'made one run' : 'waiting'} state={busy.includes(n) ? 'now' : ''} needs={f.spec.requires} gives={f.spec.provides} />{/each}</div>
		<div><Log {entries} {lit} last={7} /></div>
	</div>
</Moving>
