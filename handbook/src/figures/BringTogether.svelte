<!-- Integrate, after branches or after rounds, with each kind of integrator, and what the integrator is shown. -->
<script lang="ts">
	import { flat } from 'slickit';
	import { prune } from '../lib/play';
	import { says } from '../lib/say';
	import { ALL, flow, integrate, LAST, loop, MODEL, parallel, step } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	import Shown from '../ui/Record.svelte';
	let what = $state('branches'), how = $state(LAST), fail = $state(false);
	const write = (n: string, prompt: string) => step(n, MODEL, { prompt }, [], ['draft']);
	const f = $derived(flow('example.v1.Integrate', ['best'], [
		...(what === 'branches' ? [parallel('writers', [write('ann', 'quite a long draft')], [step('ben', MODEL, { prompt: 'short draft', ...(fail ? { fail: true } : {}) }, [], ['draft'])], [write('cy', 'a middling draft')])] : [write('ann', 'quite a long draft'), loop('improve', 2, step('revise', MODEL, { prompt: 'revised' }, ['draft'], ['draft']))]),
		integrate('bring-together', how, 'draft', 'best')
	]));
	const WHY = $derived<Record<string, string>>({ [LAST]: what === 'branches' ? 'No branch is the last one, so each gives its newest.' : 'The newest round that made one wins.', [ALL]: 'Everything, in the order the flow is written.', 'mock.v1.JudgeConfig': 'The judge chose the shortest.', 'mock.v1.MergeConfig': `The merger wrote something new. It counted the branches it was shown${fail && what === 'branches' ? ', the empty one too' : ''}.` });
</script>

<Bench flow={f} line={(m) => {
	if (m.how !== 'end') return;
	const won = flat(m.construct).filter((x) => x.name === 'best').map((x) => `“${says(x)}”`);
	return [`<b>best</b> now carries ${won.length > 1 ? `${won.length} drafts: ` : ''}${won.join(', ')}. ${WHY[how]}`, 'good'];
}}>
	{#snippet controls()}
		<Pick label="After" bind:value={what} options={[['branches', 'three branches'], ['rounds', 'a draft and two rounds']]} />
		{#if what === 'branches'}<Pick label="The second writer" bind:value={fail} options={[[false, 'answers'], [true, 'fails']]} />{/if}
		<Pick label="With" bind:value={how} options={[[LAST, 'Last'], [ALL, 'All'], ['mock.v1.JudgeConfig', 'a judge'], ['mock.v1.MergeConfig', 'a merger']]} />
	{/snippet}
	{#snippet after(_, r)}
		{@const d = r.moments.flatMap((x) => x.due).find((d) => d.construct)}
		<div class="board rec" style="margin-top:12px"><h4>{d ? 'What the component is shown' : 'What slick looks at'}</h4><Shown construct={d?.construct ?? prune(r.result!.construct, (x) => x.name === 'draft')} loops={['improve']} id="shown." /></div>
	{/snippet}
</Bench>
