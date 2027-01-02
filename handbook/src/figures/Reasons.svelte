<!-- Every reason of the book together, by what it is for. -->
<script lang="ts">
	import { AIMS, REASONS } from '../lib/reasons';
	import Reason from '../ui/Reason.svelte';
</script>

{#each Object.entries(AIMS) as [aim, [title, says]]}
	<section>
		<h3>{title}</h3>
		<p>{says}</p>
		{#each REASONS.filter((r) => r.aim === aim) as reason (reason.id)}<Reason {reason} />{/each}
	</section>
{/each}

<style>
	section + section { margin-top: 34px; }
	h3 { font-size: 24px; font-weight: 800; }
	p { margin: 4px 0 12px; color: var(--quiet); max-width: 640px; }
</style>
