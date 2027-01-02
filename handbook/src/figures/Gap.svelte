<!-- A line with a hole in it, and four parts to try. slick's check gives the verdict. -->
<script lang="ts">
	import { COMMANDS } from '../lib/parts';
	import { check, esc } from '../lib/play';
	import { flow, MODEL, QUERY, ROWS, step, SURVEY } from '../lib/write';
	import Card from '../ui/Card.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	const PARTS: Record<string, [string, string]> = {
		query: [QUERY, 'asks the snapshot a question'], index: ['mock.v1.IndexConfig', 'builds a search index first'],
		scrape: ['mock.v1.ScrapeConfig', 'logs in to the website'], chart: ['mock.v1.ChartConfig', 'draws a picture']
	};
	let at = $state('');
	const problems = $derived(check(flow('mock.v1.Line', ['matrix.v1.model-call'], [step('survey', SURVEY), ...(at ? [step(at, PARTS[at][0])] : []), step('digest', MODEL, {}, [ROWS])])).problems);
	const lacks = (name: string) => problems.filter((p) => p.step === name).flatMap((p) => p.names);
	const words = $derived(!at ? '<b class="n">digest</b> needs <code>QueryRows</code>. Nothing gives it yet.' : problems.length ? problems.map((p) => esc(p.message)).join(' ') : `<b>It fits.</b> ${at === 'index' ? 'It gives a Chart as well, which nobody here needs. Giving more is fine.' : 'It needs what is there and gives what comes next.'}`);
</script>

{#snippet part(name: string)}{@const c = COMMANDS[PARTS[name][0]]}<Card {name} note={PARTS[name][1]} needs={c.requires} gives={c.provides} missing={lacks(name)} state={at === name ? (lacks(name).length ? 'bad' : 'ok') : ''} />{/snippet}

<Moving now={at}>
	<Say html={words} tone={!at ? '' : problems.length ? 'bad' : 'good'} />
	<div class="bench">
		<div>
			<Card name="survey" note="snapshots the issues" gives={COMMANDS[SURVEY].provides} state={at ? 'ok' : ''} />
			{#if at}{@render part(at)}{:else}<div class="slot">one of these goes here</div>{/if}
			<Card name="digest" note="writes five lines" needs={[ROWS]} gives={COMMANDS[MODEL].provides} missing={lacks('digest')} state={!at ? '' : lacks('digest').length ? 'bad' : 'ok'} />
		</div>
		<div class="shelf">{#each Object.keys(PARTS) as k}{#if k === at}<div class="slot small">{k} is in the line</div>{:else}<button class="pick" onclick={() => (at = k)}>{@render part(k)}</button>{/if}{/each}</div>
	</div>
</Moving>
<p class="fine" style="margin:14px 0 0"><code>index</code>, <code>scrape</code> and <code>chart</code> are made up.</p>
