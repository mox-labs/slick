<!-- How a step finds a flow: one config type, written on both sides. -->
<script lang="ts">
	import { Catalog, check, CheckFailed } from 'slickit';
	import { INNER } from '../lib/inner';
	import { SHELF } from '../lib/parts';
	import { esc } from '../lib/play';
	import { flow, SEND, step } from '../lib/write';
	import Pick from '../ui/Pick.svelte';
	import Say from '../ui/Say.svelte';
	const V1 = 'mock.v1.DraftsConfig', V2 = 'mock.v2.DraftsConfig';
	let used = $state(V1), offered = $state(V1);
	const said = $derived.by(() => {
		const inner = { ...INNER[V1], spec: { ...INNER[V1].spec, config: offered } };
		try { check(new Catalog(...[...SHELF, inner].map((m) => JSON.stringify(m))), JSON.stringify(flow('example.v1.Weekly', ['sent'], [step('drafts', used), step('send', SEND, {}, ['best'], ['sent'])]))); return ''; }
		catch (e) { if (e instanceof CheckFailed) return e.problems.map((p) => p.message).join(' '); throw e; }
	});
</script>

<Say html={said ? esc(said) : '<b>Found.</b> The step <b class="n">drafts</b> is the flow <code>mock.v1.Drafts</code>.'} tone={said ? 'bad' : 'good'} />
<div class="pair" class:cut={said}>
	<div class="board"><h4>The outer flow has a step</h4><pre>config:
  name: drafts
  typedConfig:
    "@type": <mark>{used}</mark></pre><Pick bind:value={used} options={[[V1, 'v1'], [V2, 'v2']]} /></div>
	<svg viewBox="0 0 100 20" preserveAspectRatio="none" aria-hidden="true"><line x1="0" y1="10" x2="100" y2="10" vector-effect="non-scaling-stroke" /></svg>
	<div class="board"><h4>The inner flow says how it is used</h4><pre>kind: Flow
metadata: {'{'} name: mock.v1.Drafts {'}'}
spec:
  config: <mark>{offered}</mark></pre><Pick bind:value={offered} options={[[V1, 'v1'], [V2, 'v2']]} /></div>
</div>

<style>
	.pair { display: grid; grid-template-columns: 1fr 70px 1fr; align-items: center; }
	.pair > div { min-width: 0; }
	pre { white-space: pre-wrap; overflow-wrap: anywhere; }
	svg { width: 100%; height: 20px; }
	line { stroke: var(--good); stroke-width: 4; transition: stroke 0.3s; }
	.cut line { stroke: var(--bad); stroke-dasharray: 6 9; }
	@media (max-width: 720px) { .pair { grid-template-columns: minmax(0, 1fr); } svg { height: 40px; width: 20px; margin: auto; transform: rotate(90deg); } }
</style>
