<!-- Three flows on slick's own channel. None of them knows the others. -->
<script lang="ts">
	import type { Entry, Work } from 'slickit';
	import { Live } from '../lib/live';
	import { data, says } from '../lib/say';
	import { flow, MODEL, SEND, step } from '../lib/write';
	import Card from '../ui/Card.svelte';
	import Log from '../ui/Log.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	const FLOWS = {
		write: flow('example.v1.Write', ['drafted'], [step('write', MODEL, {}, ['asked'], ['drafted'])], { requires: ['asked'] }),
		review: flow('example.v1.Review', ['reviewed'], [step('review', MODEL, {}, ['drafted'], ['reviewed'])], { requires: ['drafted'] }),
		publish: flow('example.v1.Publish', ['published'], [step('publish', SEND, {}, ['drafted', 'reviewed'], ['published'])], { requires: ['drafted', 'reviewed'] })
	};
	const WRITES: Record<string, string> = { write: 'draft of ', review: 'review of ', publish: 'sent: ' };
	let live: Live, asked = 0;
	let entries = $state.raw<Entry[]>([]), waiting = $state.raw<Work[]>([]), lit = $state<number[]>([]), busy = $state(''), note = $state(''), count = $state(0);
	const look = () => { entries = live.entries; waiting = live.waiting; count = asked; };
	function ask(words = 'One more request on the channel.') { live.post('you', 'asked', ['the website', 'the API', 'the docs'][asked++]); lit = []; busy = ''; note = words; look(); }
	function start() { live = new Live(FLOWS); asked = 0; ask('You asked for a digest. <b class="n">write</b> has work waiting.'); }
	function next() {
		const work = live.waiting[0];
		live.run(work, (due) => [data(due.step.config.name === 'publish' ? 'mock.v1.Receipt' : 'matrix.v1.model-call', WRITES[work.flow] + says(due.frames[0]).replace(/^draft of /, ''))]);
		[lit, busy] = [work.given, work.flow];
		look();
		note = `<b class="n">${busy}</b> made one run, on ${lit.length > 1 ? 'entries' : 'entry'} ${lit.map((n) => n + 1).join(' and ')}.${waiting.length ? '' : ' Nothing is waiting now.'}`;
	}
	start();
</script>

<div class="bar"><button disabled={count > 2} onclick={() => ask()}>Ask for another</button><button class="go" disabled={!waiting.length} onclick={next}>Do the next run</button><button class="plain" onclick={start}>Start over</button></div>
<Moving now={entries}>
	<Say html={note} />
	<div class="two wide">
		<div class="flowcol">{#each Object.entries(FLOWS) as [n, f]}{@const mine = waiting.filter((x) => x.flow === n).length}<Card name={n} right={mine ? `${mine} waiting` : 'nothing to do'} state={busy === n ? 'now' : ''} needs={f.spec.requires} gives={f.spec.provides} />{/each}</div>
		<div><Log {entries} {lit} /></div>
	</div>
</Moving>
