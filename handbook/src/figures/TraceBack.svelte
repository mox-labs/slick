<!-- Make steps fail, and follow what is missing back to them. The run is slick's; the page only walks back along the names. -->
<script lang="ts">
	import { play, type Mark } from '../lib/play';
	import { flow, nameOf, SEND, step } from '../lib/write';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	import Io from '../ui/Io.svelte';
	let fails = $state<string[]>([]);
	const job = (n: string, needs: string[], gives: string) => step(n, SEND, fails.includes(n) ? { fail: true } : {}, needs, [gives]);
	const f = $derived(flow('example.v1.Release', ['customers-told'], [job('write', [], 'draft'), job('test', ['draft'], 'tests-pass'), job('approve', ['draft'], 'approved'), job('ship', ['tests-pass', 'approved'], 'shipped'), job('tell', ['shipped'], 'customers-told')]));
	const r = $derived(play(f)), marks = $derived<Record<string, Mark>>(r.moments.at(-1)!.marks), missing = $derived(r.result!.notEstablished);
	const gone = $derived(f.spec.steps.filter((s) => marks[nameOf(s)] !== 'ok').flatMap((s) => s.provides!));
	type Link = { name: string; step: string; why: string; end: boolean };
	const chain = $derived.by(() => {
		const out: Link[] = [], walk = (name: string) => {
			const s = f.spec.steps.find((x) => x.provides!.includes(name))!, n = nameOf(s);
			if (out.some((l) => l.step === n)) return;
			const end = marks[n] === 'bad', lacks = (s.requires ?? []).filter((x) => gone.includes(x));
			out.push({ name, step: n, end, why: end ? 'It failed.' : `It never started. It lacked ${lacks.join(' and ')}.` });
			if (!end) lacks.forEach(walk);
		};
		missing.forEach(walk);
		return out;
	});
	const blame = $derived(chain.filter((l) => l.end).map((l) => l.step));
	const SAYS: Record<string, string> = { ok: 'done', bad: 'failed', over: 'never started' };
</script>

<Moving now={fails}>
	<Say html={missing.length ? `<b>The customers weren’t told,</b> because <b>${blame.join(' and ')}</b> failed.` : '<b>Everything is there.</b> Tap a step to make it fail.'} tone={missing.length ? 'bad' : 'good'} />
	<div class="two">
		<div><h4 class="cap">Tap a step to make it fail</h4>{#each f.spec.steps as s (nameOf(s))}{@const n = nameOf(s)}<button class="tap" aria-pressed={fails.includes(n)} onclick={() => (fails = fails.includes(n) ? fails.filter((x) => x !== n) : [...fails, n])}><span class="step {marks[n]}"><header><div>{n}</div><span>{SAYS[marks[n]]}</span></header><Io needs={s.requires} gives={s.provides} missing={gone} /></span></button>{/each}</div>
		<div><h4 class="cap">Walking back</h4><ol class="chain">{#each chain as l, i (l.step)}<li class:end={l.end} data-k="l:{l.step}" style:animation-delay="{i * 160}ms"><code>{l.name}</code> is missing. <b>{l.step}</b> gives it. {l.why}</li>{:else}<li class="end ok">Nothing is missing.</li>{/each}</ol></div>
	</div>
</Moving>

<style>
	.tap { all: unset; display: block; width: 100%; cursor: pointer; border-radius: 9px; }
	.tap:focus-visible { outline: 3px solid var(--touch); outline-offset: 2px; }
	.tap .step { display: block; }
	.tap + .tap { margin-top: 8px; }
	.chain { list-style: none; margin: 0; padding: 0; }
	.chain li { position: relative; padding: 0 0 20px 26px; animation: in 0.35s both; }
	.chain li::before { content: ''; position: absolute; left: 4px; top: 8px; width: 9px; height: 9px; border-radius: 50%; background: var(--quiet); }
	.chain li:not(:last-child)::after { content: ''; position: absolute; left: 8px; top: 19px; bottom: -6px; border-left: 2px dashed var(--quiet); }
	.chain li.end::before { background: var(--bad); }
	.chain li.end.ok::before { background: var(--good); }
	@keyframes in { from { opacity: 0; transform: translateY(-8px); } }
</style>
