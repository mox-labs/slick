<!-- Two parts that don't answer, one dead and one slow, seen from outside and then from inside. The runs are slick's, the page keeps the time, and the letters are made up. -->
<script lang="ts">
	import { Refused, Run, type RunResult } from 'slickit';
	import { check } from '../lib/play';
	import { data } from '../lib/say';
	import { flow, SEND, step } from '../lib/write';
	import Chip from '../ui/Chip.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	const letter = check(flow('example.v1.Letter', ['letter-sent'], [step('send', SEND, {}, [], ['letter-sent'])])).flow!;
	type Act = 'again' | 'giveup' | 'numbered';
	type Job = [from: number, to: number, tone: string, text: string];
	const OUTSIDE: Job[] = [[0, 5, '', 'Try 1: no answer']];
	let act = $state<Act>(), open = $state(false), tried = $state(false);
	function world(slow: boolean, act: Act | undefined): { jobs: Job[]; letters: number; late: string; result?: RunResult } {
		const run = new Run(letter), jobs: Job[] = [slow ? [0, 7, 'bad', 'Try 1: sent, but late'] : [0, 2, 'bad', 'Try 1: crashed']];
		let letters = 0, late = '';
		const first = run.next()!, receipt = [data('mock.v1.Receipt', 'sent')];
		if (slow) letters++;
		if (!act) return { jobs, letters, late };
		if (act === 'giveup') run.skip(first, 'unanswered', 'no answer in 5 seconds');
		else run.retry(first);
		const second = run.next();
		if (slow) try { run.complete(first, receipt); } catch (e) { late = e instanceof Refused ? e.code : String(e); }
		if (second) {
			const known = act === 'numbered' && letters > 0;
			if (!known) letters++;
			run.complete(second, receipt);
			jobs.push([5, 8.4, 'good', known ? 'Try 2: already done' : 'Try 2: sent']);
		}
		return { jobs, letters, late, result: run.result() };
	}
	const worlds = $derived([world(true, act), world(false, act)]);
	const words = $derived<[string, '' | 'good' | 'bad']>(!open ? ['<b>Five seconds, and no answer from either.</b> One of them has crashed. The other is slow. Which is which?', '']
		: !act ? ['<b>The first was slow, the second had crashed.</b> Nothing outside could have told you. So whatever you do has to be right for both.', '']
		: act === 'again' ? ['<b>Right for the one that crashed.</b> The slow one has now sent two letters, and the record shows one.', 'bad']
		: act === 'giveup' ? ['<b>No letter from the one that crashed.</b> From the slow one a letter went out, and the record says <code>unanswered</code>: nobody knows.', 'bad']
		: ['<b>One letter each.</b> The slow one saw that this job was done, and didn’t do it again.', 'good']);
	const choose = (a: Act) => { act = a; if (a === 'again') tried = true; };
</script>

<div class="bar">{#if !open}<button class="go" onclick={() => (open = true)}>Look inside</button>{:else}<span>You</span><button aria-pressed={act === 'giveup'} onclick={() => choose('giveup')}>give up</button><button aria-pressed={act === 'again'} onclick={() => choose('again')}>try again</button>{#if tried}<button aria-pressed={act === 'numbered'} onclick={() => choose('numbered')}>try again, with a number on the job</button>{/if}<button class="plain" onclick={() => { open = tried = false; act = undefined; }}>Start over</button>{/if}</div>
<Moving now={[open, act]}>
	<Say html={words[0]} tone={words[1]} />
	{#each worlds as w, i}
		<h4 class="cap" style="margin-top:18px">{open ? ['Slow', 'Crashed'][i] : ['One part', 'Another'][i]}</h4>
		<div class="time" style="min-height:0"><div class="lim" style="left:50%">we stop waiting</div>
			{#each open ? w.jobs : OUTSIDE as [a, b, tone, text], j}<div class="lane2" data-k="l{i}{j}"><div class="job {tone}" style="left:{a * 10}%;width:{(b - a) * 10}%" title={text}>{text}</div></div>{/each}
			{#if !open}<div class="veil" style="left:50%">not known yet</div>{/if}</div>
		{#if open}<p class="ends"><span class:bad={w.letters > 1}><b>{['No letter', 'One letter', 'Two letters'][w.letters]}</b> went out.</span>{#if w.result}{@const s = w.result.skipped[0]}<span>slick’s record: {#if s}<code>{s.reason}</code>, try {s.attempt}{:else}<Chip name="letter-sent" tone="ok" />{/if}</span>{/if}{#if w.late}<span class="fine">Try 1 answered late, and slick refused it: <code>{w.late}</code></span>{/if}</p>{/if}
	{/each}
</Moving>

<style>
	.ends { display: flex; flex-wrap: wrap; gap: 6px 22px; margin: 8px 0 0; }
	.ends .bad b { color: var(--bad); }
</style>
