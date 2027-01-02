<!--
	Lets what it holds travel. When `now` changes, an element with a `data-k` that was here before glides from
	where it was, and a new one with a `data-by` comes out of the element whose `data-src` has that name.
-->
<script lang="ts">
	import type { Snippet } from 'svelte';
	import { move } from '../lib/motion';
	let { now, children }: { now: unknown; children: Snippet } = $props();
	let root: HTMLElement | undefined = $state();
	let was = new Map<string, DOMRect>(), from = new Map<string, DOMRect>();
	const rects = (name: 'k' | 'src') => new Map([...root!.querySelectorAll<HTMLElement>(`[data-${name}]`)].map((e) => [e.dataset[name]!, e.getBoundingClientRect()]));
	$effect.pre(() => {
		now;
		if (root) [was, from] = [rects('k'), rects('src')];
	});
	$effect(() => {
		now;
		if (!was.size) return;
		for (const e of root!.querySelectorAll<HTMLElement>('[data-k]')) {
			const b = e.getBoundingClientRect(), a = was.get(e.dataset.k!), s = a ? undefined : from.get(e.dataset.by ?? '');
			if (a) {
				if (Math.abs(a.left - b.left) + Math.abs(a.top - b.top) > 1) move(e, [{ transform: `translate(${a.left - b.left}px,${a.top - b.top}px)` }, { transform: 'none' }]);
			} else if (s) move(e, [{ transform: `translate(${s.left + s.width / 2 - b.left - b.width / 2}px,${s.top + s.height / 2 - b.top - b.height / 2}px) scale(.6)`, opacity: 0.2 }, { transform: 'none', opacity: 1 }], { duration: 650 });
			else move(e, [{ opacity: 0, transform: 'scale(.85)' }, { opacity: 1, transform: 'none' }], { duration: 300 });
		}
	});
</script>

<div bind:this={root}>{@render children()}</div>
