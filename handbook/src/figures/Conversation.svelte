<!-- Every call between a program and slick, for one short flow, as they happen on slick's own Run. -->
<script lang="ts">
	import { type Due, Refused, Run } from 'slickit';
	import { check } from '../lib/play';
	import { data, says } from '../lib/say';
	import { flow, MODEL, ROWS, step, SURVEY, QUERY } from '../lib/write';
	import Moving from '../ui/Moving.svelte';
	import Pick from '../ui/Pick.svelte';
	type Line = { from: 0 | 1 | 2; to: 0 | 1 | 2; text: string; why: string; bad?: boolean };
	let quiet = $state(false), t = $state(0);
	const checked = check(flow('example.v1.Digest', ['digest'], [step('survey', SURVEY), step('rows', QUERY, { where: 'open' }), step('digest', MODEL, { prompt: 'five lines' }, [ROWS], ['digest'])])).flow!;
	const talk = $derived.by(() => {
		const out: Line[] = [], run = new Run(checked), say = (from: Line['from'], to: Line['to'], text: string, why: string, bad = false) => out.push({ from, to, text, why, bad });
		const ask = (): Due | undefined => {
			say(0, 1, 'next()', 'The program asks what is due.');
			const due = run.next();
			if (due) say(1, 0, `${due.id}, try ${due.attempt}${due.frames.length ? `, with ${due.frames.map((f) => f.name.split('.').pop()).join(' and ')}` : ''}`, 'slick names the step and hands over the frames it requires. Nothing has run.');
			else say(1, 0, 'nothing', 'No step is due. Since none is being worked on either, the run is over.');
			return due;
		};
		const work = (due: Due, frames: any[]) => { say(0, 2, `run ${due.id}`, 'The program calls the function it has for this config.'); say(2, 0, says(frames[0]), 'The part answers with data, and that is all it does.'); run.complete(due, frames); say(0, 1, `complete(${due.id})`, 'The data goes on the Construct, with the step’s name and the conditions it achieves.'); };
		work(ask()!, [data('recon.v1.SurveyDocument', 'six issues')]);
		work(ask()!, [data(ROWS, 'the open ones')]);
		let due = ask()!;
		if (quiet) {
			say(0, 2, `run ${due.id}`, 'The program calls the model.');
			const old = due;
			run.retry(old);
			say(0, 1, 'retry(digest)', 'The program’s clock has run out. slick has no clock, so somebody has to say it.', true);
			due = ask()!;
			say(2, 0, 'five lines', 'The first try answers after all.', true);
			try { run.complete(old, [data('matrix.v1.model-call', 'five lines')]); } catch (e) { say(1, 0, e instanceof Refused ? `refused: ${e.code}` : String(e), 'The answer of a try that was given up on can’t slip in.', true); }
		}
		work(due, [data('matrix.v1.model-call', 'five lines')]);
		ask();
		const r = run.result();
		say(1, 0, `result(): ${r.established.join(', ')} is there`, 'The whole record, what was achieved, and what was given up on and why.');
		return out;
	});
	const now = $derived(talk[Math.min(t, talk.length - 1)]), WHO = ['your program', 'slick', 'the parts'], LANE = [50, 16.7, 83.3];
</script>

<Pick bind:value={quiet} onpick={(q) => (t = q ? 14 : 0)} options={[[false, 'Everybody answers'], [true, 'The model goes quiet']]} />
<p class="say" class:bad={now.bad} aria-live="polite">{now.why}</p>
<Moving now={[quiet, t]}>
	<div class="talk"><div class="heads">{#each [1, 0, 2] as i}<b>{WHO[i]}</b>{/each}</div>
		<div class="lines">{#each talk.slice(0, t + 1) as l, i (i)}{@const a = Math.min(LANE[l.from], LANE[l.to])}<div class="l" class:bad={l.bad} class:now={i === t}><div class="arrow" class:left={LANE[l.to] < LANE[l.from]} style:left="{a}%" style:width="33.3%"><span>{l.text}</span></div></div>{/each}</div></div>
</Moving>
<div class="bar steps"><button disabled={!t} onclick={() => t--}>Back</button><button class="go" disabled={t >= talk.length - 1} onclick={() => t++}>Next line</button><button class="plain" onclick={() => (t = t >= talk.length - 1 ? 0 : talk.length - 1)}>{t >= talk.length - 1 ? 'From the top' : 'All of it'}</button><span class="fine">{Math.min(t, talk.length - 1) + 1} of {talk.length}</span></div>

<style>
	.heads { display: grid; grid-template-columns: repeat(3, 1fr); text-align: center; margin-bottom: 6px; }
	.lines { background: linear-gradient(90deg, transparent calc(16.7% - 1px), var(--line) 0 calc(16.7% + 1px), transparent 0 calc(50% - 1px), var(--line) 0 calc(50% + 1px), transparent 0 calc(83.3% - 1px), var(--line) 0 calc(83.3% + 1px), transparent 0); min-height: 200px; padding-bottom: 8px; }
	.l { position: relative; height: 38px; }
	.arrow { position: absolute; bottom: 4px; border-bottom: 2px solid var(--quiet); text-align: center; animation: go 0.35s both; transform-origin: left; }
	.arrow.left { transform-origin: right; }
	@keyframes go { from { opacity: 0; transform: scaleX(0.2); } }
	.arrow::after { content: ''; position: absolute; bottom: -6px; right: 0; border: 5px solid transparent; border-left: 8px solid var(--quiet); border-right: 0; }
	.arrow.left::after { right: auto; left: 0; border: 5px solid transparent; border-right: 8px solid var(--quiet); border-left: 0; }
	.arrow span { display: block; font: 12.5px/1.25 'IBM Plex Mono', monospace; padding: 0 10px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
	.now .arrow { border-color: var(--touch); } .now .arrow::after { border-left-color: var(--touch); } .now .arrow.left::after { border-right-color: var(--touch); border-left-color: transparent; }
	.bad .arrow { border-color: var(--bad); color: var(--bad); }
	@media (max-width: 600px) { .l { height: 54px; } .arrow span { white-space: normal; font-size: 11.5px; padding: 0 4px; overflow-wrap: anywhere; } .heads { font-size: 14px; } }
</style>
