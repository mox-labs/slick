<!-- Three plugins in front of a web service. Move one, and find out from traffic or from the check. The plugins are made up. -->
<script lang="ts">
	import { check, esc } from '../lib/play';
	import { wait } from '../lib/motion';
	import { flow, SEND, step } from '../lib/write';
	import Io from '../ui/Io.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	const P: Record<string, [string[], string, string]> = { 'log': [[], 'request-logged', 'writes the request down'], 'find-country': [[], 'country-known', 'works out where it came from'], 'rate-limit': [['country-known'], 'within-limit', 'decides how many it may send'] };
	let order = $state(['log', 'find-country', 'rate-limit']), at = $state(-1), broke = $state(false), note = $state<[string, '' | 'good' | 'bad']>(['Three plugins, one after another. Nothing has come in yet.', '']);
	let token = 0;
	function swap(i: number, j: number) { token++; [order[i], order[j]] = [order[j], order[i]]; at = -1; broke = false; note = ['You moved a plugin. The gateway started without a word.', '']; }
	async function send() {
		const my = ++token, seen = new Set<string>();
		broke = false;
		for (const [i, n] of order.entries()) {
			at = i; note = [`The request is at <b class="n">${n}</b>.`, '']; await wait(650); if (my !== token) return;
			if (P[n][0].some((x) => !seen.has(x))) { broke = true; note = [`<b>The request failed.</b> <b>${n}</b> asked for the country, and nobody had worked it out. A customer found this.`, 'bad']; return; }
			seen.add(P[n][1]);
		}
		at = 3; note = ['<b>The request got through.</b>', 'good'];
	}
	function ask() {
		token++; at = -1; broke = false;
		const problems = check(flow('mock.v1.Gateway', ['within-limit'], order.map((n) => step(n, SEND, {}, P[n][0], [P[n][1]])))).problems;
		note = problems.length ? [`<b>Refused before any traffic.</b> ${problems.map((p) => esc(p.message)).join(' ')}`, 'bad'] : ['<b>The check passes.</b> Each plugin has what it needs by its turn.', 'good'];
	}
</script>

<div class="bar"><button class="go" onclick={send}>Send a request</button><button onclick={ask}>Ask the check first</button></div>
<Moving now={[order.join(), at, broke]}>
	<Say html={note[0]} tone={note[1]} />
	<div class="row3">{#each order as n, i (n)}
		<div class="step {at === i ? (broke ? 'bad' : 'now') : at > i ? 'ok' : ''}" data-k="p:{n}"><header><div style="display:block">{n} <span>{P[n][2]}</span></div></header><Io needs={P[n][0]} gives={[P[n][1]]} />
			{#if at === i}<span class="req" data-k="request">request</span>{/if}
			<div class="bar" style="margin:8px 0 0"><button class="sq" aria-label="Move {n} earlier" disabled={!i} onclick={() => swap(i, i - 1)}>←</button><button class="sq" aria-label="Move {n} later" disabled={i === 2} onclick={() => swap(i, i + 1)}>→</button></div></div>
	{/each}</div>
</Moving>

<style>
	.row3 { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 210px), 1fr)); gap: 12px; align-items: start; }
	.row3 .step { margin: 0; position: relative; }
	.req { position: absolute; top: -12px; right: 10px; background: var(--touch); color: var(--on); border-radius: 20px; padding: 1px 11px; font-size: 14px; }
</style>
