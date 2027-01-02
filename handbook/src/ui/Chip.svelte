<!-- A name of something: a flag for a condition, a shape for a type. `tone`: ok, no (missing) or lit (being handed over). -->
<script lang="ts">
	import { markOf } from '../lib/mark';
	import { short } from '../lib/play';
	let { name, tone = '', note = '', k, by }: { name: string; tone?: '' | 'ok' | 'no' | 'lit'; note?: string; k?: string; by?: string } = $props();
</script>

<span class="chip {tone}" class:cond={!name.includes('.')} data-k={k} data-by={by}><svg viewBox="0 0 12 12" aria-hidden="true"><path d={markOf(name)} /></svg><span>{short(name)}{#if note}{' '}<small>{note}</small>{/if}</span></span>
