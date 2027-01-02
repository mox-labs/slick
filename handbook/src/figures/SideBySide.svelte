<!-- Parallel: two to four writers who can't see each other. -->
<script lang="ts">
	import { flow, MODEL, parallel, step } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	const SAY: [string, string][] = [['ann', 'quite a long draft'], ['ben', 'short draft'], ['cy', 'a middling draft'], ['dee', 'another long draft']];
	let n = $state(3), what = $state('free');
	const f = $derived(flow('example.v1.Parallel', ['draft'], [parallel('writers', ...SAY.slice(0, n).map(([name, prompt], i) =>
		[what === 'peek' && i === 1 ? step(name, MODEL, { prompt: 'an answer to ann' }, ['ann-done'], ['draft']) : step(name, MODEL, { prompt, ...(what === 'fail' && i === 1 && { fail: true }) }, [], what === 'peek' && !i ? ['draft', 'ann-done'] : ['draft'])]))]));
</script>

<Bench flow={f} line={(m) => (m.how === 'refused' ? ['<b>Refused before running.</b> ben needs <code>ann-done</code>, and ann is in the branch beside. A branch sees what was there before the Parallel, and never its neighbours.', 'bad'] : undefined)}>
	{#snippet controls()}
		<Pick label="Writers" bind:value={n} options={[[2, '2'], [3, '3'], [4, '4']]} />
		<Pick bind:value={what} options={[['free', 'All work'], ['fail', 'ben fails'], ['peek', 'ben waits for ann']]} />
	{/snippet}
</Bench>
