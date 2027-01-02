<!-- One choice slick makes: what else it could do, why it doesn't, and what that costs. -->
<script lang="ts">
	import { CHAPTERS } from '../lib/book';
	import { place } from '../lib/place.svelte';
	import type { Reason } from '../lib/reasons';
	import { inline } from '../lib/text';
	let { reason: r }: { reason: Reason } = $props();
	const chapter = $derived(CHAPTERS.find((c) => c.id === r.chapter && c.id !== place.id));
</script>

<details class="why">
	<summary>{r.why}{#if r.proposal}{' '}<span class="tagline">a proposal</span>{/if}</summary>
	<dl>
		<dt>It could be different</dt><dd>{@html inline(r.other)}</dd>
		<dt>Why it isn’t</dt><dd>{@html inline(r.because)}</dd>
		<dt>The price</dt><dd>{@html inline(r.price)}</dd>
	</dl>
	{#if chapter}<p><a href="#{chapter.id}">See it in “{chapter.title}”</a></p>{/if}
</details>

<style>
	.why { max-width: 640px; margin: 0; }
	summary { font-weight: 700; }
	dl { margin: 0 0 12px; display: grid; grid-template-columns: 120px minmax(0, 1fr); gap: 8px 18px; }
	dt { color: var(--quiet); font-size: 15px; padding-top: 2px; } dd { margin: 0; }
	a { color: var(--touch); }
	@media (max-width: 560px) { dl { grid-template-columns: minmax(0, 1fr); gap: 0; } dd { margin-bottom: 10px; } }
</style>
