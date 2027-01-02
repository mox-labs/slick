<!-- A channel: everything that was put on it, in order. -->
<script lang="ts">
	import type { Entry } from 'slickit';
	import { short } from '../lib/play';
	import { says } from '../lib/say';
	let { entries, lit = [], last = 9, title = 'The channel' }: { entries: Entry[]; lit?: number[]; last?: number; title?: string } = $props();
	const shown = $derived(entries.slice(-last));
</script>

<h4 class="cap">{title}</h4>
<div class="log" style="min-height:0">
	{#if entries.length > last}<span class="fine">{entries.length - last} earlier</span>{/if}
	{#each shown as e (e.sequence)}
		<div class="entry" class:lit={lit.includes(e.sequence)} data-k="e{e.sequence}" data-by={e.author}>
			<span class="mono">{e.sequence + 1}</span>
			<span><b>{e.author}</b> {says(e as any)}<small>{short(e.name)}{#if e.about.length}, about {e.about.map((n) => n + 1).join(' and ')}{/if}</small></span>
		</div>
	{:else}<span class="fine">Empty.</span>{/each}
</div>
