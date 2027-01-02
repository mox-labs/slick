<!-- A Construct. Rounds and branches are boxes inside it, unless it is read `flat`. -->
<script lang="ts">
	import { type Construct, flat as readFlat, type Frame } from 'slickit';
	import { condition, keyOf, place } from '../lib/play';
	import { says } from '../lib/say';
	import Chip from './Chip.svelte';
	import Self from './Record.svelte';
	let { construct, lit = new Set(), won = [], loops = [], quiet = true, flat = false, id = '' }:
		{ construct: Construct; lit?: Set<string>; won?: string[]; loops?: string[]; quiet?: boolean; flat?: boolean; id?: string } = $props();
	/** Quiet: a frame under its type is left out when the same step added it under a condition. */
	const shown = (all: Frame[]) => all.filter((f) => !(quiet && !condition(f.name) && all.some((g) => g.author === f.author && condition(g.name))));
	type Row = { frames: Frame[] } | { lost: string; why: string } | { box: string; part: NonNullable<Construct['parts']>[number]; inside?: boolean };
	const rows = $derived.by(() => {
		if (flat) return [{ frames: shown(readFlat(construct)) }] as Row[];
		const out: Row[] = [];
		for (const part of construct.parts ?? []) {
			if (part.construct) out.push({ box: !part.step ? 'what it was handed' : `${loops.includes(part.step!) ? 'round' : 'branch'} ${part.index}`, part });
			else {
				const last = out.at(-1), frames = shown((part.frames ?? []) as Frame[]);
				if (last && 'frames' in last) last.frames.push(...frames);
				else out.push({ frames: [...frames] });
			}
			// A flow's own lost steps are shown inside it.
			if (!part.inside) {
				for (const s of part.skipped ?? []) out.push({ lost: place(s.id ?? ''), why: `${s.reason}${s.message ? `: “${s.message}”` : ''}` });
				for (const id of part.passedOver ?? []) out.push({ lost: place(id), why: 'never started' });
			}
			if (part.inside) out.push({ box: `inside ${part.step}, to look at`, part, inside: true });
		}
		return out;
	});
</script>

{#each rows as row}
	{#if 'frames' in row}
		{#if row.frames.length}<div class="list">{#each row.frames as f (keyOf(f))}<Chip name={f.name} tone={lit.has(keyOf(f)) ? 'lit' : won.includes(f.name) ? 'ok' : ''} note={says(f) || f.author} k="{id}f:{keyOf(f)}" by={f.author} />{/each}</div>{/if}
	{:else if 'lost' in row}
		<p class="lost"><b>{row.lost}</b> {row.why}</p>
	{:else}
		<div class="box" class:within={row.inside} data-k="{id}g:{row.box}{row.part.step}">
			<div class="cap">{row.box}</div>
			<Self construct={(row.inside ? row.part.inside : row.part.construct)!} {lit} {won} {loops} {quiet} id="{id}{row.part.step}{row.part.index ?? ''}." />
		</div>
	{/if}
{/each}

<style>
	.lost { margin: 6px 0; padding: 4px 10px; border: 1.5px dashed var(--bad); border-radius: 5px; font-size: 14px; color: var(--bad); }
</style>
