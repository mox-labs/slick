<!-- One step, or one flow on a channel. `state` is now, ok, bad or over. -->
<script lang="ts">
	import type { Snippet } from 'svelte';
	import Io from './Io.svelte';
	let { name, note = '', right = '', state = '', focus = false, k, needs = [], gives = [], missing = [], met = [], children }:
		{ name: string; note?: string; right?: string; state?: string; focus?: boolean; k?: string; needs?: string[]; gives?: string[]; missing?: string[]; met?: string[]; children?: Snippet } = $props();
</script>

<div class="step {state}" class:focus data-k={k ?? `s:${name}`} data-src={name}>
	<header><div style="display:block">{name}{#if note}{' '}<span>{note}</span>{/if}</div>{#if right}<span>{right}</span>{/if}</header>
	<Io {needs} {gives} {missing} {met} />
	{@render children?.()}
</div>
