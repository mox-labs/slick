<!-- One script for each request: the same work written again, and the same bug to mend again. A drawing. -->
<script lang="ts">
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	const SHEETS: [string, [string, string][]][] = [
		['Open and forgotten issues', [['get', 'get the issues'], ['pick', 'pick the open'], ['pick', 'pick the forgotten'], ['write', 'write five lines']]],
		['Only the forgotten ones', [['get', 'get the issues'], ['pick', 'pick the forgotten'], ['write', 'write five lines']]],
		['What closed this month', [['get', 'get the issues'], ['pick', 'pick the closed'], ['write', 'write five lines']]]
	];
	const LINE = ['One script. Four pieces of code to read before you trust it.', 'Two scripts, seven pieces. Three of them you have read before.', 'Three scripts, ten pieces. Each of them gets the issues its own way.'];
	let n = $state(1), bug = $state(false), fixed = $state<number[]>([]);
	const all = $derived(fixed.length === 3);
	const words = $derived(!bug ? LINE[n - 1] : all ? 'The same bug, fixed three times.' : fixed.length ? `Fixed in ${fixed.length} of 3.` : 'Issues moved in from another repository are missing. In which script? All three. Tap each one to fix it.');
</script>

<div class="bar">
	{#each SHEETS as [title], i}<button aria-pressed={i < n} disabled={i > n} onclick={() => { if (i === n) n++; }}>{title}</button>{/each}
	<button disabled={n < 3 || bug} onclick={() => (bug = true)}>Find a bug</button>
	{#if n > 1}<button class="plain" onclick={() => { n = 1; bug = false; fixed = []; }}>Start over</button>{/if}
</div>
<Moving now={[n, bug, fixed.length]}>
	<Say html={words} tone={bug && !all ? 'bad' : ''} />
	<div class="sheets">
		{#each SHEETS as [, work], i}
			{#if i < n}
				<div class="sheet" data-k="sheet{i}"><h4>script {i + 1}</h4>
					{#each work as [kind, what], j}
						{#if bug && !j && !fixed.includes(i)}<button class="band-{kind} work broken" onclick={() => fixed.push(i)}>{what}<small>fix it here</small></button>
						{:else}<div class="band-{kind} work" style:animation-delay="{j * 130}ms">{what}{#if bug && !j}<small>fixed</small>{/if}</div>{/if}
					{/each}
				</div>
			{:else}<div class="sheet ghost" aria-hidden="true"></div>{/if}
		{/each}
	</div>
</Moving>
<p class="fine" style="margin:14px 0 0">A drawing, with made-up issues.</p>

<style>
	.work { animation: drop 0.38s both; }
	@keyframes drop { from { opacity: 0; transform: translateY(-18px); } }
</style>
