<!-- The digest flow as one step of a weekly one. The check goes all the way down. -->
<script lang="ts">
	import { Catalog, check as slickCheck, CheckFailed, type Problem } from 'slickit';
	import { OPEN, steps } from '../lib/digest';
	import { SHELF } from '../lib/parts';
	import { flow, integrate, MODEL, parallel, SEND, step } from '../lib/write';
	import Card from '../ui/Card.svelte';
	import Chip from '../ui/Chip.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	import Steps from '../ui/Steps.svelte';
	let open = $state(true), whole = $state(true);
	const S = steps(true);
	const inner = $derived(flow('mock.v1.Digest', ['digest-chosen'], [
		...(whole ? [S.survey] : []), S['open-issues'], S['stale-issues'],
		parallel('attempts', ...['a', 'b', 'c'].map((x) => [step(`draft-${x}`, MODEL, { prompt: x }, [OPEN, 'stale-issues-selected'], ['digest-drafted'])])),
		integrate('choose', 'mock.v1.JudgeConfig', 'digest-drafted', 'digest-chosen')
	], { config: 'mock.v1.DigestConfig' }));
	const outer = flow('mock.v1.Weekly', ['posted'], [step('digest-flow', 'mock.v1.DigestConfig'), step('post', SEND, {}, ['digest-chosen'], ['posted'])]);
	function problemsOf(f: object, more: object[] = []): Problem[] {
		try { slickCheck(new Catalog(...[...SHELF, ...more].map((m) => JSON.stringify(m))), JSON.stringify(f)); return []; }
		catch (e) { if (e instanceof CheckFailed) return e.problems; throw e; }
	}
	const inside = $derived(problemsOf(inner)), problems = $derived(problemsOf(outer, [inner]));
	const missing = $derived(Object.fromEntries(inside.map((p) => [p.step, p.names])));
</script>

<div class="bar"><button class="go" onclick={() => (open = !open)}>{open ? 'Fold it' : 'Open it'}</button><button onclick={() => (whole = !whole)}>{whole ? 'Take the snapshot out' : 'Put it back'}</button></div>
<Moving now={[open, whole]}>
	<Say html={!problems.length ? '<b>The weekly flow passes the check.</b>' : open ? `<b>${inside.map((p) => p.step).join(' and ')}</b> need <code>SurveyDocument</code>, and nothing before them gives that.` : '<b>digest-flow doesn’t pass its own check.</b> Open it to see where.'} tone={problems.length ? 'bad' : 'good'} />
	<div class="comb flow" class:bad={problems.length} data-k="fold"><div class="cap"><b>A flow</b> digest-flow</div>
		{#if open}<div class="flowcol"><Steps steps={inner.spec.steps} view={{ missing }} /></div>{:else}<p class="fine">{inner.spec.steps.length} steps inside</p>{/if}
		<div class="io"><span>gives</span><div><Chip name="digest-chosen" tone={problems.length ? '' : 'ok'} /></div></div>
	</div>
	<div style="height:10px"></div>
	<Card name="post" note="sends it out (made up)" needs={['digest-chosen']} gives={['posted']} />
</Moving>
