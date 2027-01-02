<!-- The digest waits for rows, or for both facts; it stands last, or between the queries. -->
<script lang="ts">
	import { digest, type Name, NAMES, QUERIES } from '../lib/digest';
	import Bench from '../ui/Bench.svelte';
	import Digest from '../ui/Digest.svelte';
	import Pick from '../ui/Pick.svelte';
	let facts = $state(false), between = $state(false), placing = $state(false), fails = $state<string[]>(['stale-issues']);
	const order = $derived<Name[]>(between ? ['survey', 'open-issues', 'digest', 'stale-issues'] : NAMES);
	const flow = $derived(digest(order, facts, fails));
	const line = (ran: boolean): [string, '' | 'good' | 'bad'] => {
		if (facts) return ran ? ['<b>The digest ran,</b> and was handed both selections.', 'good'] : ['<b>No digest.</b> ' + (fails.length > 1 ? 'Neither fact came to hold.' : `${fails[0]} failed, so its fact never came to hold.`), 'bad'];
		if (!ran) return [between ? '<b>No digest.</b> When its turn came there were no rows.' : '<b>No digest.</b> There were no rows.', 'bad'];
		if (between) return [fails.length ? '<b>The digest ran before stale-issues did.</b> It saw the open issues and nothing else.' : '<b>The check passes.</b> The digest ran before the second query, so it never saw the forgotten issues.', 'bad'];
		return fails.length ? ['<b>The digest ran on half of what you asked for.</b> Rows were all it asked for, and there were some.', 'bad'] : ['<b>The digest ran.</b> It was handed two sets of rows, and nothing says it needed both.', ''];
	};
</script>

<Bench {flow} title="The board" line={(m, r) => (m.how === 'end' ? line(r.moments.some((x) => x.due.some((d) => d.step.config.name === 'digest'))) : undefined)}>
	{#snippet controls()}
		<Pick bind:value={placing} onpick={(p) => { facts = between = false; fails = p ? [] : ['stale-issues']; }} options={[[false, 'A query fails'], [true, 'The digest in the wrong place']]} />
		<Pick label="The digest waits for" bind:value={facts} options={[[false, 'rows'], [true, 'both facts']]} />
		{#if placing}<Pick label="The digest comes" bind:value={between} options={[[false, 'last'], [true, 'between the queries']]} />
		{:else}<div class="bar">{#each QUERIES as n}<button class="flip" aria-pressed={fails.includes(n)} onclick={() => (fails = fails.includes(n) ? fails.filter((x) => x !== n) : [...fails, n])}>{n}: {fails.includes(n) ? 'fails' : 'works'}</button>{/each}</div>{/if}
	{/snippet}
	{#snippet after(m, r)}
		{@const d = r.moments.flatMap((x) => x.due).find((d) => d.step.config.name === 'digest')}
		{#if m.how === 'end' && d}<Digest from={d.frames.map((f) => f.author ?? '')} />{/if}
	{/snippet}
</Bench>
