<!--
	The frame of a figure. Its height is set beforehand, so the words below stay where they are while the figure changes
	inside it. `heights.json` has the tallest each one gets, as `tools/walk.js` measured it. One that gets taller still keeps that.
-->
<script lang="ts">
	import type { Snippet } from 'svelte';
	import heights from '../lib/heights.json';
	let { id, children }: { id: string; children: Snippet } = $props();
	let inner: HTMLElement;
	let tallest = $state(0), width = 0;
	const measured = $derived(location.search === '?measure' ? [] : ((heights as Record<string, number[][]>)[id] ?? []));
	/** The taller of the two widths that were measured on either side of this one. */
	const set = (w: number) => Math.max(measured.findLast(([at]) => at <= w)?.[1] ?? 0, measured.find(([at]) => at >= w)?.[1] ?? 0);
	$effect(() => {
		const seen = new ResizeObserver(() => {
			if (inner.offsetWidth !== width) [width, tallest] = [inner.offsetWidth, set(inner.offsetWidth)];
			// What a reader opens takes its room only while it is open.
			const opened = [...inner.querySelectorAll<HTMLDetailsElement>('details[open]')].reduce((n, d) => n + d.offsetHeight - d.querySelector('summary')!.offsetHeight, 0);
			tallest = Math.max(tallest, inner.offsetHeight - opened);
		});
		seen.observe(inner);
		return () => seen.disconnect();
	});
</script>

<div class="stage" {id}><div style:min-height="{tallest}px"><div class="flow-root" bind:this={inner}>{@render children()}</div></div></div>

<style>
	.flow-root { display: flow-root; }
</style>
