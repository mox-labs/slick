<!--
	A list on which an approval does or doesn't say what it is about. With "about", slick's own channel decides.
	Without it, this page plays the plain rule: take the newest digest.
-->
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
	const ABOUT = ['website', 'API', 'docs'], ASK = 'digest-asked', DONE = 'digest-written', OK = 'digest-approved', OUT = 'digest-published';
	const write = flow('mock.v1.Write', [DONE], [step('write', MODEL, {}, [ASK], [DONE])], { requires: [ASK] });
	const publish = flow('mock.v1.Publish', [OUT], [step('send', SEND, {}, [DONE, OK], [OUT])], { requires: [DONE, OK] });
	let about = $state(false), entries = $state.raw<Entry[]>([]), note = $state<[string, '' | 'good' | 'bad']>(['', '']), approved = $state<number[]>([]), busy = $state(''), lit = $state<number[]>([]);
	let live: Live;
	const answer = (text: string) => (d: any) => [data(d.step.config.name === 'write' ? 'matrix.v1.model-call' : 'mock.v1.Receipt', text)];
	function ask() {
		const what = ABOUT[entries.filter((e) => e.name === ASK).length];
		live.post('you', ASK, `asks for the ${what} digest`);
		const work = live.waiting[0];
		live.run(work, answer(`wrote the ${what} digest`));
		entries = live.entries; busy = 'write'; lit = [...work.given, entries.length - 1];
		note = [`<b class="n">write</b> was waiting for that, and has written the ${what} digest.`, ''];
	}
	function approve(at: number) {
		const meant = says(entries[at] as any).replace('wrote ', ''), newest = entries.findLastIndex((e) => e.name === DONE), goes = about ? at : newest;
		// Without "about" the approval is tied to the newest digest, which is what taking the newest comes to.
		live.post('you', OK, 'approves', [goes]);
		approved = [...approved, at];
		const went = says(entries[goes] as any).replace('wrote ', '');
		live.run(live.waiting[0], answer(`sent ${went}`));
		entries = live.entries.map((e) => (e.name === OK && !about && e.sequence === live.entries.length - 2 ? { ...e, about: [] } : e.name === OUT && !about ? { ...e, about: [] } : e));
		busy = 'publish'; lit = [goes, entries.length - 2, entries.length - 1];
		note = went === meant ? [`<b>${went} went out,</b> the one you approved.`, 'good'] : [`<b>${went} went out.</b> You approved ${meant}.`, 'bad'];
	}
	function start() { live = new Live({ write, publish }); approved = []; ask(); }
	start();
</script>

<div class="bar"><button disabled={entries.filter((e) => e.name === ASK).length > 2} onclick={ask}>Ask for a digest</button><button class="plain" onclick={start}>Start over</button></div>
<Pick label="Entries say what they are about" bind:value={about} options={[[false, 'no'], [true, 'yes']]} onpick={start} />
<Moving now={entries}>
	<Say html={note[0]} tone={note[1]} />
	<div class="two wide">
		<div class="flowcol"><Card name="write" state={busy === 'write' ? 'now' : ''} needs={[ASK]} gives={[DONE]} /><Card name="publish" state={busy === 'publish' ? 'now' : ''} needs={[DONE, OK]} gives={[OUT]} />
			<div class="bar">{#each entries.filter((e) => e.name === DONE && !approved.includes(e.sequence)) as e (e.sequence)}<button class="go" onclick={() => approve(e.sequence)}>Approve {says(e as any).replace('wrote ', '')}</button>{/each}</div>
		</div>
		<div><Log {entries} {lit} /></div>
	</div>
</Moving>
{#if !about}<p class="fine" style="margin:12px 0 0">With “no”, this page takes the newest digest. slick never does that: it goes by what each entry is about.</p>{/if}
