<!-- A person, an agent or a rule approves. The flows before and after don't change. -->
<script lang="ts">
	import type { Entry } from 'slickit';
	import { Live } from '../lib/live';
	import { data, says } from '../lib/say';
	import { flow, MODEL, SEND, step } from '../lib/write';
	import Card from '../ui/Card.svelte';
	import Log from '../ui/Log.svelte';
	import Moving from '../ui/Moving.svelte';
	import Pick from '../ui/Pick.svelte';
	import Say from '../ui/Say.svelte';
	const YES = 'mock.v1.Approval', WORDS = [180, 320, 150, 410];
	type Who = 'person' | 'agent' | 'rule';
	const TELL: Record<Who, [string, string]> = {
		person: ['you', 'Takes as long as it takes. Nothing runs meanwhile.'], agent: ['an agent', 'Answers at once, and this one likes everything.'], rule: ['a monitor', 'At most 200 words, every time, without being asked.']
	};
	let who = $state<Who>('person'), entries = $state.raw<Entry[]>([]), lit = $state<number[]>([]), busy = $state(''), note = $state<[string, '' | 'good' | 'bad']>(['', '']), judged = $state<number[]>([]);
	let live: Live, asked = 0;
	const write = flow('example.v1.Write', ['drafted'], [step('write', MODEL, {}, ['asked'], ['drafted'])], { requires: ['asked'] });
	const publish = flow('example.v1.Publish', ['published'], [step('publish', SEND, {}, ['drafted', YES], ['published'])], { requires: ['drafted', YES] });
	const approve = (atMost: number) => flow('example.v1.Approve', [YES], [step('approve', 'mock.v1.ApproveConfig', { atMost }, ['drafted'])], { requires: ['drafted'] });
	function settle(from: number) {
		for (let work = live.waiting[0]; work; work = live.waiting[0]) {
			busy = work.flow;
			live.run(work, work.flow === 'write' ? () => [data('matrix.v1.model-call', `${WORDS[(asked - 1) % 4]} words`)] : work.flow === 'publish' ? (due) => [data('mock.v1.Receipt', `sent ${says(due.frames[0])}`)] : undefined);
		}
		entries = live.entries; lit = entries.slice(from).map((e) => e.sequence);
	}
	const sent = () => entries.at(-1)?.name === 'published';
	function ask() {
		asked++;
		settle(live.post('you', 'asked', `digest ${asked}, please`));
		const n = WORDS[(asked - 1) % 4];
		note = who === 'person' ? [`A draft of ${n} words is on the channel. It waits for you, and nothing is running.`, ''] : sent() ? [`<b>${n} words went out.</b> ${who === 'agent' ? (n > 200 ? 'The agent finished its reading and said yes. Was it right?' : 'The agent said yes.') : 'The monitor found that the rule holds.'}`, who === 'agent' && n > 200 ? 'bad' : 'good'] : [`<b>${n} words stayed here.</b> The monitor left the approval out.`, 'good'];
	}
	function judge(at: number, yes: boolean) {
		judged = [...judged, at];
		if (yes) settle(live.post('you', YES, 'yes', [at]));
		note = yes ? ['<b>It went out,</b> now that you said yes.', 'good'] : ['You left it. A no needs no entry: nothing was waiting for one.', ''];
	}
	function start() { live = new Live({ write, ...(who === 'person' ? {} : { approve: approve(who === 'rule' ? 200 : 0) }), publish }); asked = 0; judged = []; ask(); }
	const open = $derived(who === 'person' ? entries.filter((e) => e.name === 'drafted' && !judged.includes(e.sequence)) : []);
	start();
</script>

<Pick label="Who approves" bind:value={who} onpick={start} options={[['person', 'a person'], ['agent', 'an agent'], ['rule', 'a monitor with a rule']]} />
<div class="bar"><button class="go" onclick={ask}>Ask for a digest</button><button class="plain" onclick={start}>Start over</button></div>
<Moving now={[entries, judged.length]}>
	<Say html={note[0]} tone={note[1]} />
	<div class="two wide">
		<div class="flowcol"><Card name="write" needs={['asked']} gives={['drafted']} />
			<div class="chair" data-src="approve"><Card name={TELL[who][0]} k="chair" state="focus" needs={['drafted']} gives={[YES]}>{#snippet children()}<p class="fine" style="margin:8px 0 0">{TELL[who][1]}</p>{#each open as e (e.sequence)}<div class="bar" style="margin:8px 0 0"><span>entry {e.sequence + 1}, {says(e as any)}</span><button class="go" onclick={() => judge(e.sequence, true)}>Yes</button><button onclick={() => judge(e.sequence, false)}>No</button></div>{/each}{/snippet}</Card></div>
			<Card name="publish" needs={['drafted', YES]} gives={['published']} /></div>
		<div><Log {entries} {lit} last={8} /></div>
	</div>
</Moving>
