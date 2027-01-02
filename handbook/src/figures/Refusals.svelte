<!-- Mistakes, each refused by slick's own check, and mended. -->
<script lang="ts">
	import { check, esc } from '../lib/play';
	import { flow, type Flow, integrate, LAST, loop, MODEL, step } from '../lib/write';
	import Chip from '../ui/Chip.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	import Steps from '../ui/Steps.svelte';
	const draft = (n = 'ann', gives = ['draft']) => step(n, MODEL, { prompt: 'a draft' }, [], gives), last = () => integrate('choose', LAST, 'draft', 'best');
	const change = (f: Flow, how: (f: Flow) => void) => { how(f); return f; };
	const N = 'example.v1.Mistake';
	const CASES: Record<string, [string, () => Flow, () => Flow]> = {
		early: ['Used before it is made', () => flow(N, ['best'], [last(), draft()]), () => flow(N, ['best'], [draft(), last()])],
		promise: ['A promise nobody keeps', () => flow(N, ['digest-sent'], [draft()]), () => flow(N, ['draft'], [draft()])],
		none: ['No promise at all', () => flow(N, [], [draft()]), () => flow(N, ['draft'], [draft()])],
		index: ['A condition that isn’t listed', () => change(flow(N, ['draft'], [draft()]), (f) => (f.spec.conditions = [])), () => flow(N, ['draft'], [draft()])],
		twice: ['Two steps, one name', () => flow(N, ['draft'], [draft(), draft()]), () => flow(N, ['draft'], [draft(), draft('ben')])],
		part: ['A part nobody has', () => flow(N, ['draft'], [step('ann', 'mock.v1.Missing', {}, [], ['draft'])]), () => flow(N, ['draft'], [draft()])],
		zero: ['A loop of no rounds', () => flow(N, ['draft'], [loop('again', 0, draft())]), () => flow(N, ['draft'], [loop('again', 1, draft())])],
		names: ['Last, of two names', () => change(flow(N, ['best'], [draft('ann', ['draft', 'note']), last()]), (f) => (f.spec.steps[1].requires = ['draft', 'note'])), () => flow(N, ['best'], [draft('ann', ['draft', 'note']), last()])]
	};
	let at = $state('early'), mended = $state(false);
	const f = $derived(CASES[at][mended ? 2 : 1]()), problems = $derived(check(f).problems);
</script>

<div class="bar">{#each Object.entries(CASES) as [k, [title]]}<button aria-pressed={at === k} onclick={() => { at = k; mended = false; }}>{title}</button>{/each}</div>
<Moving now={[at, mended]}>
	{#each problems as p}<p class="say bad"><code>{p.code}</code> {@html esc(p.message)}</p>{:else}<Say html="<b>It passes.</b>" tone="good" />{/each}
	<div class="two wide">
		<div class="flowcol"><Steps steps={f.spec.steps} view={{ missing: Object.fromEntries(problems.filter((p) => p.step).map((p) => [p.step, p.names])) }} /></div>
		<div><h4 class="cap">This flow promises</h4><div class="list">{#each f.spec.provides as n}<Chip name={n} tone={problems.some((p) => p.code === 'unmet-provides') ? 'no' : ''} />{:else}<span class="fine">nothing</span>{/each}</div><div class="bar"><button class="go" onclick={() => (mended = !mended)}>{mended ? 'Break it again' : 'Mend it'}</button></div></div>
	</div>
</Moving>
