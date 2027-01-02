<!-- Eight names to sort: what something is, or what holds here. -->
<script lang="ts">
	import Chip from '../ui/Chip.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	type Sort = 'is' | 'there' | 'happened';
	const TITLE: Record<Sort, string> = { is: 'What it is', there: 'It is there to use', happened: 'It has happened' };
	const NAMES: [string, Sort, string][] = [
		['recon.v1.QueryRows', 'is', 'Rows are rows in any flow. The query that made them can say so.'],
		['open-issues-selected', 'there', 'These are also rows. That they are the open issues, chosen for this digest, only the flow knows.'],
		['approved', 'happened', 'Somebody said yes. There may be nothing in it to read.'],
		['mock.v1.TestReport', 'is', 'A report is a report, whether the tests passed or not.'],
		['tests-pass', 'happened', 'A claim about the world, and somebody could check it.'],
		['draft', 'there', 'The thing is a piece of text. Being the draft is its role here.'],
		['recon.v1.SurveyDocument', 'is', 'A snapshot of some sources. It would be one in any flow.'],
		['letter-sent', 'happened', 'You can’t use it for anything. You can only be glad, and go on.']
	];
	let n = $state(2), note = $state<[string, '' | 'good']>(['Two are sorted. Where does the next one go?', '']);
	const next = $derived(NAMES[n]);
	function put(as: Sort) {
		const [name, is, why] = NAMES[n], shown = name.split('.').pop();
		note = [`${as === is ? '' : `<b>${TITLE[is]}.</b> `}<code>${shown}</code>: ${why}`, as === is ? 'good' : ''];
		n++;
	}
</script>

<Moving now={n}>
	<Say html={note[0]} tone={note[1]} />
	<div class="ask">{#if next}<Chip name={next[0]} k={next[0]} /><div class="bar">{#each Object.keys(TITLE) as s}<button onclick={() => put(s as Sort)}>{TITLE[s as Sort]}</button>{/each}</div>{:else}<button onclick={() => { n = 2; note = ['Two are sorted. Where does the next one go?', '']; }}>Again</button>{/if}</div>
	<div class="three">{#each Object.entries(TITLE) as [s, title]}<div class="board"><h4>{title}</h4><p class="fine">{s === 'is' ? 'A type. The component says it.' : 'A condition. The flow says it.'}</p><div class="list">{#each NAMES.slice(0, n).filter((x) => x[1] === s) as x (x[0])}<Chip name={x[0]} k={x[0]} />{/each}</div></div>{/each}</div>
</Moving>

<style>
	.ask { display: flex; flex-wrap: wrap; align-items: center; gap: 10px 18px; margin: 14px 0; min-height: 56px; }
	.ask .bar { margin: 0; }
	.three { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 210px), 1fr)); gap: 12px; }
</style>
