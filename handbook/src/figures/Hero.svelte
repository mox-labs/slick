<!-- A whole run, over and over, with nothing to press. -->
<script lang="ts">
	import { calm } from '../lib/motion';
	import { play } from '../lib/play';
	import { flow, integrate, MODEL, parallel, QUERY, step, SURVEY } from '../lib/write';
	import Moving from '../ui/Moving.svelte';
	import Record from '../ui/Record.svelte';
	import Steps from '../ui/Steps.svelte';
	const f = flow('example.v1.Digest', ['digest'], [
		step('survey', SURVEY, {}, [], ['issues-in']),
		parallel('writers', [step('ann', MODEL, { prompt: 'five dry lines' }, ['issues-in'], ['draft'])], [step('ben', MODEL, { prompt: 'five lively lines' }, ['issues-in'], ['draft'])]),
		integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'digest')
	]);
	const r = play(f);
	let t = $state(calm ? r.moments.length - 1 : 0);
	const m = $derived(r.moments[t]);
	$effect(() => {
		if (calm) return;
		const on = setInterval(() => { if (!document.hidden) t = (t + 1) % r.moments.length; }, 1700);
		return () => clearInterval(on);
	});
</script>

<Moving now={m}>
	<div class="two wide">
		<div class="flowcol"><Steps steps={f.spec.steps} view={{ marks: m.marks }} /></div>
		<div class="board rec"><h4>What there is so far</h4>{#if m.construct.parts?.length}<Record construct={m.construct} lit={m.lit} won={m.how === 'end' ? ['digest'] : []} />{:else}<span class="fine">Nothing yet.</span>{/if}</div>
	</div>
</Moving>
