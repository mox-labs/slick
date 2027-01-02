<!-- The Construct of a run, with branches kept apart or read flat. -->
<script lang="ts">
	import { flow, integrate, MODEL, parallel, QUERY, step, SURVEY } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	let flat = $state(false);
	const branch = (n: string, where: string, prompt: string) => [step(`pick-${n}`, QUERY, { where }), step(n, MODEL, { prompt }, [], ['draft'])];
	const f = flow('example.v1.Record', ['best'], [step('survey', SURVEY), parallel('writers', branch('ann', 'open', 'quite a long draft'), branch('ben', 'forgotten', 'short draft')), integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'best')]);
</script>

<Bench flow={f} {flat} quiet={false}>{#snippet controls()}<Pick bind:value={flat} options={[[false, 'Kept apart'], [true, 'Read flat']]} />{/snippet}</Bench>
