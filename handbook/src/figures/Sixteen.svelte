<!-- Every way the four steps can go, each played on slick. A cell says how it went once it has been opened. -->
<script lang="ts">
	import { digest, NAMES } from '../lib/digest';
	import { play } from '../lib/play';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	const RUNS = [...Array(16).keys()].map((bits) => {
		const bad = NAMES.filter((_, i) => (bits >> i) & 1), r = play(digest(NAMES, true, bad)).result!;
		return { bad, ok: !r.notEstablished.length, blame: r.skipped.map((s) => s.id), over: r.passedOver };
	});
	const good = RUNS.filter((r) => r.ok).length, named = RUNS.filter((r) => !r.ok && r.blame.length).length;
	let at = $state(-1), seen = $state<number[]>([]);
	const r = $derived(RUNS[at]), all = $derived(seen.length === 16);
	function look(i: number) { at = i; if (!seen.includes(i)) seen = [...seen, i]; }
</script>

<Moving now={[at, seen.length]}>
	<Say html={!r ? 'Each dot is a step that will work, each ring one that will fail. Open a Monday.' : r.ok ? '<b>Every step worked,</b> and the digest is there.' : `<b>The digest is missing because ${r.blame.join(' and ')} failed.</b>${r.over.length ? ` Never started: ${r.over.join(', ')}.` : ''}`} tone={!r ? '' : r.ok ? 'good' : 'bad'} />
	<div class="two">
		<div><h4 class="cap">Sixteen ways it can go</h4>
			<div class="runs">{#each RUNS as x, i}{@const open = seen.includes(i)}<button class={open ? (x.ok ? 'g' : 'b') : ''} aria-pressed={i === at} aria-label="{x.bad.length ? `${x.bad.join(', ')} would fail` : 'all steps work'}{open ? '' : ', not opened yet'}" onclick={() => look(i)}><span class="dots">{#each NAMES as n}<i class:f={!x.bad.includes(n)}></i>{/each}</span>{open ? (x.ok ? 'digest' : 'missing') : '?'}</button>{/each}</div>
			{#if !all}<button class="plain" onclick={() => (seen = [...RUNS.keys()])}>Open the rest</button>{/if}
		</div>
		{#if r}<div><h4 class="cap">This one</h4>{#each NAMES as n}{@const k = r.over.includes(n) ? 'over' : r.bad.includes(n) ? 'bad' : 'ok'}<div class="step mini {k}" data-k="r{n}">{n}<span>{{ ok: 'worked', bad: 'failed', over: 'never started' }[k]}</span></div>{/each}</div>{/if}
	</div>
</Moving>
{#if all}<p class="tally"><b>{good}</b> has the digest. <b>{named}</b> name a step that failed. <b>{16 - good - named}</b> leave you guessing.</p>{/if}
