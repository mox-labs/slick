<!-- One choice out of a few. -->
<script lang="ts" generics="T extends string | number | boolean">
	let { value = $bindable(), options, label = '', onpick }: { value: T; options: [T, string][]; label?: string; onpick?: (v: T) => void } = $props();
</script>

<div class="bar" role="group" aria-label={label || undefined}>
	{#if label}<span>{label}</span>{/if}
	{#each options as [v, text]}<button aria-pressed={value === v} onclick={() => { value = v; onpick?.(v); }}>{text}</button>{/each}
</div>
