<!-- A week of waiting, twice: one long run, and short runs with a list. A drawing. -->
<script lang="ts">
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	let two = $state(false), restart = $state(false);
	const NIGHT = 1.8;
	type Bar = { lane: number; from: number; to: number; kind: 'doing' | 'idle' | 'dot'; text: string; k: string };
	// In days from Monday morning: asked, and approved.
	const ASKS = $derived([{ id: 'a', at: 0.1, yes: 2.6 }, ...(two ? [{ id: 'b', at: 1.2, yes: 4.1 }] : [])]);
	const long = $derived<Bar[]>(ASKS.flatMap(({ id, at, yes }, i) => [
		{ lane: i, from: at, to: at + 0.35, kind: 'doing', text: 'write', k: `${id}1` }, { lane: i, from: at + 0.35, to: restart ? NIGHT : yes, kind: 'idle', text: 'waiting for a yes', k: `${id}2` },
		...(restart ? [] : [{ lane: i, from: yes, to: yes + 0.35, kind: 'doing', text: 'publish', k: `${id}3` }])] as Bar[]));
	const short = $derived<Bar[]>(ASKS.flatMap(({ id, at, yes }) => [
		{ lane: 0, from: at, to: at + 0.35, kind: 'doing', text: 'write', k: `${id}4` }, { lane: 2, from: yes, to: yes + 0.35, kind: 'doing', text: 'publish', k: `${id}5` },
		...([[at - 0.06, 'asked'], [at + 0.38, 'draft'], [yes - 0.1, 'yes'], [yes + 0.38, 'sent']] as [number, string][]).map(([x, text], j) => ({ lane: 1, from: x, to: x + 0.1, kind: 'dot', text, k: `${id}n${j}` }))] as Bar[]));
	const alive = $derived(ASKS.reduce((n, a) => n + a.yes + 0.35 - a.at, 0)), work = $derived(ASKS.length * 0.7);
</script>

{#snippet week(title: string, lanes: string[], bars: Bar[], list: boolean)}
	<h4 class="cap" style="margin-top:18px">{title}</h4>
	<div class="days">{#each ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'] as d}<span>{d}</span>{/each}</div>
	<div class="lanes">{#each lanes as name, i}<div class="lane" class:list={list && i === 1}><small>{name}</small>{#each bars.filter((b) => b.lane === i) as b (b.k)}<i class={b.kind} data-k={b.k} style:left="{b.from * 20}%" style:width="{b.kind === 'dot' ? '' : `${(b.to - b.from) * 20}%`}" title={b.text}><em>{b.text}</em></i>{/each}</div>{/each}
		{#if restart}<div class="night" style:left="{NIGHT * 20}%"></div>{/if}</div>
{/snippet}

<div class="bar"><button aria-pressed={two} onclick={() => (two = !two)}>A second request on Tuesday</button><button class="flip" aria-pressed={restart} onclick={() => (restart = !restart)}>The machine restarts on Tuesday night</button></div>
<Moving now={[two, restart]}>
	<Say html={restart ? `<b>The long run is gone,</b> with all it knew, and nobody will publish ${two ? 'either of them' : 'it'}. In the other week nothing was running at the time.` : `The long way, something has to be running for <b>${alive.toFixed(1)} days</b>. The other way it is <b>${work.toFixed(1)}</b>, which is the work itself.`} tone={restart ? 'bad' : ''} />
	{@render week('One long run', ASKS.map((_, i) => `run ${i + 1}`), long, false)}
	{@render week('Short runs and a list', ['the flow that writes', 'the list', 'the flow that publishes'], short, true)}
</Moving>
<p class="fine" style="margin:12px 0 0">A drawing, not a measurement. The list has to be kept somewhere that survives a restart. slick’s channel isn’t yet: it lives in the memory of one program.</p>

<style>
	.lanes { position: relative; }
	.night { position: absolute; top: 0; bottom: 0; border-left: 3px dashed var(--bad); }
	.days { display: grid; grid-template-columns: repeat(5, 1fr); font-size: 14px; color: var(--quiet); }
	.days span { border-left: 1px solid var(--line); padding-left: 6px; }
	.lane { position: relative; height: 78px; background: repeating-linear-gradient(90deg, var(--line) 0 1px, transparent 1px 20%); border-top: 1px solid var(--line); }
	.lane small { position: absolute; left: 6px; top: 4px; color: var(--quiet); font-size: 14px; }
	.lane.list { background-color: var(--touchw); height: 92px; }
	i { position: absolute; top: 32px; height: 30px; border-radius: 5px; font-style: normal; font-size: 13px; }
	em { font-style: normal; position: absolute; left: 6px; top: 5px; white-space: nowrap; }
	.doing { background: var(--touch); color: var(--on); }
	.doing em { left: 0; top: -19px; color: var(--ink); }
	.idle { background: repeating-linear-gradient(135deg, var(--badw) 0 7px, transparent 7px 14px); border: 1px solid var(--bad); overflow: hidden; }
	.dot { width: 11px; height: 11px; top: 43px; border-radius: 50%; background: var(--ink); }
	.dot em { left: 50%; transform: translateX(-50%); top: -21px; }
	.dot:nth-of-type(even) em { top: 11px; }
</style>
