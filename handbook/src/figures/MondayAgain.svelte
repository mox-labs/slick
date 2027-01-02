<!-- The whole book in one place: a digest flow, somebody in the approver's chair and a publisher, on slick's own channel, with four things to try. -->
<script lang="ts">
	import type { Entry } from 'slickit';
	import { type Name, NAMES, OPEN, STALE, steps } from '../lib/digest';
	import { Live } from '../lib/live';
	import { data, says } from '../lib/say';
	import { flow, MODEL, SEND, step } from '../lib/write';
	import Card from '../ui/Card.svelte';
	import Log from '../ui/Log.svelte';
	import Moving from '../ui/Moving.svelte';
	import Pick from '../ui/Pick.svelte';
	import Say from '../ui/Say.svelte';
	import Steps from '../ui/Steps.svelte';
	const YES = 'mock.v1.Approval', WHAT = ['the website', 'the API', 'the docs', 'the app', 'the shop', 'the kit'], WORDS = [180, 320, 150, 410, 120, 260];
	const inner = steps(true);
	const digest = flow('example.v1.Digest', ['digest-written'], [{ ...inner.survey, requires: ['digest-asked'] }, ...NAMES.slice(1).map((n) => inner[n as Name])], { requires: ['digest-asked'] });
	const approve = flow('example.v1.Approve', [YES], [step('approve', 'mock.v1.ApproveConfig', { atMost: 200 }, ['digest-written'])], { requires: ['digest-written'] });
	const publish = flow('example.v1.Publish', ['published'], [step('send', SEND, {}, ['digest-written', YES], ['published'])], { requires: ['digest-written', YES] });
	let live: Live, asked = 0;
	let entries = $state.raw<Entry[]>([]), lit = $state<number[]>([]), chair = $state<'you' | 'monitor'>('you'), broken = $state(false), open = $state(false), note = $state<[string, '' | 'good' | 'bad']>(['', '']), done = $state<string[]>([]), count = $state(0);
	const TASKS: [string, string][] = [
		['older', 'Ask for two digests, and approve the older one.'], ['left', 'Publish one while another still waits for an answer.'],
		['blame', 'Let a query fail, and find out why a digest is missing.'], ['chair', 'Put a monitor in the chair. What happens to the ones that were waiting?']
	];
	const tick = (k: string) => { if (!done.includes(k)) done = [...done, k]; };
	const drafts = (l: Entry[]) => l.filter((e) => e.name === 'digest-written');
	const answered = (l: Entry[], e: Entry) => l.some((x) => x.name === YES && x.about.includes(e.sequence));
	const waiting = $derived(drafts(entries).filter((e) => !answered(entries, e)));
	/** Everything that is waiting gets its run, except the monitor's while a person has the chair. */
	function settle(from: number) {
		const lost: string[] = [], sent: string[] = [];
		for (let work; (work = live.waiting.find((w) => w.flow !== 'approve' || chair === 'monitor')); ) {
			const ends = live.channel.endings.length, job = work, topic = says(live.entries[job.given[0]] as any);
			live.run(job, job.flow === 'approve' ? undefined : (due) => {
				const n = due.step.config.name;
				if (n === 'stale-issues' && broken) throw new Error('no answer');
				if (n === 'send') { sent.push(topic); return [data('mock.v1.Receipt', `sent ${topic}`)]; }
				if (n === 'digest') { const i = WHAT.findIndex((w) => topic.endsWith(w)); return [data('matrix.v1.model-call', `${WORDS[i]} words on ${WHAT[i]}`)]; }
				return [data(n === 'survey' ? 'recon.v1.SurveyDocument' : 'recon.v1.QueryRows', n)];
			});
			lost.push(...live.channel.endings.slice(ends).flatMap((e) => (e.skipped ? [e.id] : [])));
		}
		entries = live.entries; lit = entries.slice(from).map((e) => e.sequence);
		return { lost, sent };
	}
	function ask() {
		const topic = WHAT[asked % 6]; asked++; count = asked;
		const { lost, sent } = settle(live.post('you', 'digest-asked', topic));
		if (lost.length) { tick('blame'); note = [`<b>No digest on ${topic},</b> because <b>${lost.join(' and ')}</b> failed. What it would have given never came, so the digest step never started.`, 'bad']; }
		else note = sent.length ? [`<b>Published,</b> ${sent.join(' and ')}. The monitor found it short enough.`, 'good'] : [`A digest on ${topic} is written. ${chair === 'you' ? 'It waits for you.' : 'It is over 200 words, and the monitor left the approval out.'}`, ''];
	}
	function yes(at: Entry) {
		const older = waiting.some((e) => e.sequence > at.sequence), topic = says(at as any);
		settle(live.post('you', YES, 'yes', [at.sequence]));
		if (older) tick('older');
		if (drafts(entries).some((e) => !answered(entries, e))) tick('left');
		note = [`<b>Published: ${topic}.</b> ${older ? 'You approved the older one, and that is the one that went out.' : 'That is the one you approved.'}`, 'good'];
	}
	function sit(who: string) {
		if (who === 'you') { note = ['The chair is yours again.', '']; return; }
		const before = waiting.length, { sent } = settle(entries.length);
		if (before) tick('chair');
		note = before ? [`<b>The monitor took up what was waiting.</b> ${sent.length ? `It approved ${sent.length}, and ${sent.length > 1 ? 'they have' : 'it has'} gone out.` : 'All of it was over 200 words, so it approved nothing.'} The other two flows are as they were.`, 'good'] : ['A monitor has the chair. It approves at most 200 words, and nothing was waiting for it.', ''];
	}
	function start() { live = new Live({ digest, approve, publish }); asked = 0; count = 0; chair = 'you'; broken = false; entries = []; lit = []; note = ['Three flows are open on the channel, and nobody has asked for anything.', '']; }
	start();
</script>

<ul class="tasks">{#each TASKS as [k, text]}<li class:did={done.includes(k)}>{text}</li>{/each}</ul>
<div class="bar"><button class="go" disabled={count > 5} onclick={ask}>Ask for a digest</button><button class="flip" aria-pressed={broken} onclick={() => (broken = !broken)}>stale-issues: {broken ? 'fails' : 'works'}</button><button class="plain" onclick={start}>Start over</button></div>
<Pick label="In the chair" bind:value={chair} onpick={sit} options={[['you', 'you'], ['monitor', 'a monitor, 200 words at most']]} />
<Moving now={[entries, open]}>
	<Say html={note[0]} tone={note[1]} />
	<div class="two wide">
		<div class="flowcol">
			{#if open}<div class="comb flow"><div class="cap"><b>A flow</b> digest</div><Steps steps={digest.spec.steps} view={{}} /></div>{:else}<Card name="digest" right="4 steps inside" needs={['digest-asked']} gives={['digest-written']} />{/if}
			<button class="plain" onclick={() => (open = !open)}>{open ? 'Fold it' : 'Look inside'}</button>
			<Card name={chair === 'you' ? 'you' : 'monitor'} k="chair" needs={['digest-written']} gives={[YES]}>{#snippet children()}{#if chair === 'you'}{#each waiting as e (e.sequence)}<div class="bar" style="margin:8px 0 0"><button class="go" onclick={() => yes(e)}>Yes to entry {e.sequence + 1}</button></div>{/each}{/if}{/snippet}</Card>
			<Card name="publish" needs={['digest-written', YES]} gives={['published']} />
		</div>
		<div><Log {entries} {lit} last={9} /></div>
	</div>
</Moving>
{#if done.length === 4}<p class="say good"><b>All four.</b> You put parts together, lost one and found out why, and kept several pieces of work apart. That is what slick is for.</p>{/if}

<style>
	.tasks { list-style: none; margin: 0 0 16px; padding: 0; display: grid; gap: 6px; }
	.tasks li { padding-left: 30px; position: relative; }
	.tasks li::before { content: ''; position: absolute; left: 0; top: 4px; width: 17px; height: 17px; border: 2px solid var(--quiet); border-radius: 50%; transition: background 0.3s; }
	.tasks li.did::before { background: var(--good); border-color: var(--good); }
	.tasks li.did { color: var(--quiet); }
</style>
