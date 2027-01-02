<!-- Three attempts at a digest, side by side or in rounds, brought together in three ways. -->
<script lang="ts">
	import { flat, type Frame } from 'slickit';
	import { says } from '../lib/say';
	import { ALL, flow, integrate, LAST, loop, MODEL, parallel, type Step, step } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	let side = $state(true), how = $state('mock.v1.JudgeConfig'), apart = $state(true);
	const pick = (n: string, needs: string[] = []) => step(n, MODEL, { prompt: 'picks' }, needs, ['issues-picked']);
	const SAY = ['a long draft', 'short draft', 'the longest draft of all'];
	const attempts = $derived<Step[]>(side
		? [parallel('attempts', ...['a', 'b', 'c'].map((x, i) => [pick(`pick-${x}`), step(`draft-${x}`, MODEL, { prompt: SAY[i] }, ['issues-picked'], ['digest-drafted'])]))]
		: [pick('pick'), step('draft', MODEL, { prompt: 'first draft' }, ['issues-picked'], ['digest-drafted']), loop('attempts', 2, pick('pick-again', ['digest-drafted']), step('revise', MODEL, { prompt: 'revised' }, ['issues-picked', 'digest-drafted'], ['digest-drafted']))]);
	const f = $derived(flow('mock.v1.Drafts', ['digest-chosen'], [...attempts, integrate('choose', how, 'digest-drafted', 'digest-chosen')]));
	const chosen = (all: Frame[]) => all.filter((x) => x.name === 'digest-chosen').map((x) => `“${says(x).replace(/, having.*/, '')}”`);
</script>

<Bench flow={f} flat={!apart} title="The board" line={(m) => {
	if (m.how !== 'end') return;
	if (!apart) return ['One list. Nothing marks where one attempt ends and the next begins.', ''];
	const won = chosen(flat(m.construct));
	return [`<b>digest-chosen</b> carries ${won.length > 1 ? `${won.length} drafts: ` : ''}${won.join(', ')}.`, 'good'];
}}>
	{#snippet controls()}
		<Pick bind:value={side} options={[[true, 'Side by side'], [false, 'Round after round']]} />
		<Pick label="Bring together" bind:value={how} options={[[LAST, 'the last'], [ALL, 'all of them'], ['mock.v1.JudgeConfig', 'a judge chooses']]} />
		<Pick bind:value={apart} options={[[true, 'Grouped'], [false, 'Lay it flat']]} />
	{/snippet}
</Bench>
