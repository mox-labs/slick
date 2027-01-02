<!-- The glossary's answer, next to the word that was tapped. -->
<script lang="ts">
	import { CHAPTERS } from '../lib/book';
	import { open } from '../lib/glossary.svelte';
	import { inline } from '../lib/text';
	import { place } from '../lib/place.svelte';
	const close = () => { open.term = undefined; open.at = undefined; };
	let card: HTMLElement | undefined = $state();
	const spot = $derived.by(() => {
		if (!open.at) return '';
		const r = open.at.getBoundingClientRect(), width = Math.min(340, innerWidth - 32);
		return `width:${width}px;left:${Math.max(16, Math.min(innerWidth - width - 16, r.left)) + scrollX}px;top:${r.bottom + 8 + scrollY}px`;
	});
	const chapter = $derived(CHAPTERS.find((c) => c.id === open.term?.chapter));
	$effect(() => { place.id; close(); });
</script>

<svelte:window onkeydown={(e) => { if (e.key === 'Escape' && open.at) { const at = open.at; close(); at.focus(); } }} onclick={(e) => { if (open.at && !card?.contains(e.target as Node) && !open.at.contains(e.target as Node)) close(); }} />
{#if open.term}
	<div class="card" bind:this={card} style={spot} role="status">
		<b>{open.term.term}</b>
		<p>{@html inline(open.term.says)}</p>
		{#if chapter && chapter.id !== place.id}<a href="#{chapter.id}">Read “{chapter.title}”</a>{/if}
	</div>
{/if}

<style>
	.card { position: absolute; z-index: 20; background: var(--card); border: 2px solid var(--touch); border-radius: 10px; padding: 13px 16px; font-size: 16px; line-height: 1.45; }
	b { font: 800 20px Alegreya, Georgia, serif; }
	p { margin: 4px 0 8px; }
	a { color: var(--touch); }
</style>
