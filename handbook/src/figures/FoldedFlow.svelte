<!-- A flow used as one step of another. -->
<script lang="ts">
	import { flow, SEND, step } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	let folded = $state(false);
	const f = flow('example.v1.Weekly', ['sent'], [step('drafts', 'mock.v1.DraftsConfig'), step('send', SEND, {}, ['best'], ['sent'])]);
</script>

<Bench flow={f} {folded}>{#snippet controls()}<Pick bind:value={folded} options={[[false, 'Open'], [true, 'Folded']]} />{/snippet}</Bench>
