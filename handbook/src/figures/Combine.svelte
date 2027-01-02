<!-- Four ways to put the combinators inside each other. -->
<script lang="ts">
	import { ALL, flow, type Flow, integrate, LAST, loop, MODEL, parallel, step } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	type Way = 'rounds' | 'writers' | 'refine' | 'nested';
	const WAY: Record<Way, [string, string, string]> = {
		rounds: ['Rounds of drafts', 'A Parallel inside a Loop. Nobody reads anything, so round 2 is two fresh tries.', '<b>Last</b> took one draft from each branch of round 2. Round 1 is on the record and was not chosen.'],
		writers: ['Writers who revise', 'A Loop inside each branch. Each writer reads only their own drafts.', '<b>Last</b> took each writer’s newest revision.'],
		refine: ['Choose every round', 'A judge closes each round, and the next round starts from what it chose.', 'In round 2 the writers had read two frames called <code>best</code>, the start and the first choice. The judge was handed the drafts of both rounds, each of them once.'],
		nested: ['A flow in a branch', 'One branch is a whole flow. The other is a single step.', 'The inner flow handed out only its <code>best</code>. Its own drafts stayed inside.']
	};
	let way = $state<Way>('rounds');
	const TWO = [['ann', 'quite a long draft'], ['ben', 'short draft']];
	const write = ([n, prompt]: string[]) => step(n, MODEL, { prompt }, [], ['draft']);
	const MAKE: Record<Way, () => Flow> = {
		rounds: () => flow('example.v1.RoundsOfDrafts', ['best'], [loop('again', 2, parallel('writers', ...TWO.map((x) => [write(x)]))), integrate('bring-together', LAST, 'draft', 'best')]),
		writers: () => flow('example.v1.WritersWhoRevise', ['best'], [parallel('writers', ...TWO.map((x) => [write(x), loop(`${x[0]}-improves`, 2, step(`${x[0]}-revises`, MODEL, { prompt: x[0] }, ['draft'], ['draft']))])), integrate('bring-together', LAST, 'draft', 'best')]),
		refine: () => flow('example.v1.ChooseEveryRound', ['best'], [step('start', MODEL, { prompt: 'start' }, [], ['best']), loop('again', 2, parallel('writers', ...TWO.map(([n]) => [step(n, MODEL, { prompt: n }, ['best'], ['draft'])])), integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'best'))]),
		nested: () => flow('example.v1.FlowInABranch', ['chosen'], [parallel('sources', [step('drafts', 'mock.v1.DraftsConfig')], [step('cy', MODEL, { prompt: 'mine' }, [], ['best'])]), integrate('bring-together', ALL, 'best', 'chosen')])
	};
	const f = $derived(MAKE[way]());
</script>

<Bench flow={f} fromStart line={(m) => (m.how === 'end' ? [WAY[way][2], 'good'] : undefined)}>
	{#snippet controls()}<Pick bind:value={way} options={Object.entries(WAY).map(([k, v]) => [k as Way, v[0]])} /><p class="kind">{WAY[way][1]}</p>{/snippet}
</Bench>
