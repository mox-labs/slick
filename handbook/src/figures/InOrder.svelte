<!-- Four steps in a row. One can fail, and only what needs it stops. -->
<script lang="ts">
	import { flow, MODEL, QUERY, ROWS, SEND, step, SURVEY } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	let fail = $state(false);
	const f = $derived(flow('example.v1.Order', ['digest-written', 'logged'], [step('survey', SURVEY), step('rows', QUERY, { where: 'open', ...(fail ? { fail } : {}) }), step('digest', MODEL, { prompt: 'five lines' }, [ROWS], ['digest-written']), step('log', SEND, {}, [], ['logged'])]));
</script>

<Bench flow={f}>{#snippet controls()}<Pick bind:value={fail} options={[[false, 'rows works'], [true, 'rows fails']]} />{/snippet}</Bench>
