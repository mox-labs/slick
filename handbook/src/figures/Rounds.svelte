<!-- Loop: one step, a few rounds, each handed all that came before. -->
<script lang="ts">
	import { flow, loop, MODEL, step } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	let n = $state(3), first = $state(true);
	const f = $derived(flow('example.v1.Loop', ['draft'], [...(first ? [step('first', MODEL, { prompt: 'first draft' }, [], ['draft'])] : []), loop('improve', n, step('revise', MODEL, { prompt: 'revised' }, ['draft'], ['draft']))]));
</script>

<Bench flow={f} line={(m) => (m.how === 'refused' ? ['<b>Refused before running.</b> In round 1 <b>revise</b> needs a <code>draft</code>, and there is none. What it will make later doesn’t count.', 'bad'] : undefined)}>
	{#snippet controls()}
		<Pick label="Rounds" bind:value={n} options={[[1, '1'], [2, '2'], [3, '3'], [4, '4']]} />
		<Pick bind:value={first} options={[[true, 'With a first draft'], [false, 'Without one']]} />
	{/snippet}
</Bench>
