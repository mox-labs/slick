<!-- The digest's run, one moment at a time, with queries that can fail. -->
<script lang="ts">
	import { digest, NAMES, QUERIES } from '../lib/digest';
	import Bench from '../ui/Bench.svelte';
	import Digest from '../ui/Digest.svelte';
	let fails = $state<string[]>([]);
	const flow = $derived(digest(NAMES, false, fails));
</script>

<Bench {flow} fromStart title="The board" line={(m, r) => m.how !== 'end' ? undefined : r.result!.notEstablished.length ? ['<b>No digest.</b> It requires <code>QueryRows</code>, and there are none.', 'bad'] : ['<b>The digest is there.</b>', 'good']}>
	{#snippet controls()}<div class="bar">{#each QUERIES as n}<button class="flip" aria-pressed={fails.includes(n)} onclick={() => (fails = fails.includes(n) ? fails.filter((x) => x !== n) : [...fails, n])}>{n}: {fails.includes(n) ? 'fails' : 'works'}</button>{/each}</div>{/snippet}
	{#snippet after(m, r)}
		{@const d = r.moments.flatMap((x) => x.due).find((d) => d.step.config.name === 'digest')}
		{#if m.how === 'end' && d}<Digest from={d.frames.map((f) => f.author ?? '')} />{/if}
	{/snippet}
</Bench>
