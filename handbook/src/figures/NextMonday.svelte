<!-- The three requests again, answered from parts. -->
<script lang="ts">
	import { DONE, OPEN, STALE, steps } from '../lib/digest';
	import { check, esc } from '../lib/play';
	import { flow, MODEL, QUERY, step } from '../lib/write';
	import Chip from '../ui/Chip.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	import Steps from '../ui/Steps.svelte';
	const ASKS: [string, string][] = [['stale', 'Only the forgotten ones'], ['closed', 'What closed this month'], ['reviews', 'Add the reviews people are waiting for']];
	const S = steps(true), CLOSED = 'closed-issues-selected', REV = 'reviews-selected', write = (...needs: string[]) => step('digest', MODEL, { prompt: 'five lines' }, needs, [DONE]);
	let ask = $state(''), brought = $state(false);
	const list = $derived(ask === 'stale' ? [S.survey, S['stale-issues'], write(STALE)]
		: ask === 'closed' ? [S.survey, step('closed-issues', QUERY, { where: 'closed this month' }, [], [CLOSED]), write(CLOSED)]
		: ask === 'reviews' ? [S.survey, S['open-issues'], S['stale-issues'], ...(brought ? [step('reviews', 'mock.v1.ReviewsConfig', {}, [], [REV])] : []), write(OPEN, STALE, REV)]
		: [S.survey, S['open-issues'], S['stale-issues'], write(OPEN, STALE)]);
	const problems = $derived(check(flow('gnx.v1.IssueDigest', [DONE], list)).problems);
	const missing = $derived(Object.fromEntries(problems.map((p) => [p.step, p.names])));
	const counts = $derived(({ stale: [3, 0, 0], closed: [3, 1, 0], reviews: [4, 0, brought ? 1 : 0] } as Record<string, number[]>)[ask] ?? ['–', '–', '–']);
	const FITS: Record<string, string> = { '': 'This is Monday’s flow.', stale: 'One step fewer. New code: none.', closed: 'One config changed. New code: none.', reviews: 'One new part, to write, try out and keep.' };
</script>

<div class="bar">{#each ASKS as [k, t]}<button aria-pressed={ask === k} onclick={() => { ask = k; brought = false; }}>{t}</button>{/each}{#if ask}<button class="plain" onclick={() => (ask = '')}>Monday’s flow</button>{/if}</div>
<Moving now={[ask, brought]}>
	<Say html={problems.length ? problems.map((p) => esc(p.message)).join(' ') : `<b>It fits.</b> ${FITS[ask]}`} tone={problems.length ? 'bad' : 'good'} />
	<div class="two wide">
		<div class="flowcol"><Steps steps={list.slice(0, -1)} view={{ missing }} />{#if ask === 'reviews' && !brought}<div class="slot">nothing gives <Chip name={REV} tone="no" /><div class="bar" style="justify-content:center"><button class="go" onclick={() => (brought = true)}>Bring a part</button></div></div>{/if}<Steps steps={list.slice(-1)} view={{ missing }} /></div>
		<div class="counts">{#each ['steps reused', 'configs changed', 'new parts'] as t, i}<div><span class="big">{counts[i]}</span><span>{t}</span></div>{/each}</div>
	</div>
</Moving>
