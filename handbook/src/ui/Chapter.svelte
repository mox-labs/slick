<!--
	One chapter: its words from a Markdown file, and a figure wherever a line says `::figure Name`.
	`[[term]]` or `[[shown|term]]` opens the glossary's answer where you are.
-->
<script lang="ts">
	import type { Component } from 'svelte';
	import { blocks } from '../lib/text';
	import { ask } from '../lib/glossary.svelte';
	import { REASONS } from '../lib/reasons';
	import Reason from './Reason.svelte';
	import Stage from './Stage.svelte';
	let { id }: { id: string } = $props();
	const words = import.meta.glob<string>('../chapters/*.md', { eager: true, query: '?raw', import: 'default' });
	const figures = import.meta.glob<Component>('../figures/*.svelte', { eager: true, import: 'default' });
	const text = $derived(blocks(words[`../chapters/${id}.md`] ?? ''));
	function tap(e: MouseEvent) {
		const t = (e.target as HTMLElement).closest<HTMLElement>('[data-term]');
		if (t) ask(t.dataset.term!, t);
	}
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
<div onclick={tap}>
	{#each text as b}
		{#if 'figure' in b}
			{@const Figure = figures[`../figures/${b.figure}.svelte`]}
			<Stage id="figure-{b.figure.toLowerCase()}">{#if Figure}<Figure />{:else}<p class="fine">{b.figure} is not here yet.</p>{/if}</Stage>
		{:else if 'why' in b}<div class="whys">{#each REASONS.filter((r) => b.why.includes(r.id)) as reason (reason.id)}<Reason {reason} />{/each}</div>
		{:else}{@html b.html}{/if}
	{/each}
</div>

<style>
	.whys { margin: 0 0 30px; }
</style>
