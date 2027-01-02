<!-- What something needs and gives. Names in `missing` are marked as not there. -->
<script lang="ts">
	import Chip from './Chip.svelte';
	let { needs = [], gives = [], missing = [], met = [] }: { needs?: string[]; gives?: string[]; missing?: string[]; met?: string[] } = $props();
</script>

<div class="io">
	{#if needs.length}<span>needs</span><div>{#each needs as n}<Chip name={n} tone={missing.includes(n) ? 'no' : met.includes(n) ? 'ok' : ''} />{/each}</div>{/if}
	{#if gives.length}<span>gives</span><div>{#each gives as n}<Chip name={n} />{/each}</div>{/if}
</div>
