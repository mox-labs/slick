<!-- Every pair joined by hand, against one shared edge. Arithmetic. -->
<script lang="ts">
	let n = $state(3), m = $state(3);
	const y = (i: number, k: number) => 125 + (i - (k - 1) / 2) * 29;
	const tools = $derived([...Array(n).keys()]), places = $derived([...Array(m).keys()]);
</script>

<p class="say" aria-live="polite">{n * m === n + m ? 'Four either way.' : `By hand: ${n * m}. Through the shared edge: ${n + m}.${n * m < n + m ? ' With so little to join, the shared edge is extra work.' : ''}`}</p>
<div class="bar"><label class="r">Tools<input type="range" min="1" max="8" bind:value={n} /></label><label class="r">Places that use them<input type="range" min="1" max="8" bind:value={m} /></label></div>
<div class="two">
	<div><h4 class="cap">Each pair by hand</h4>
		<svg class="pic" viewBox="0 0 300 250" role="img" aria-label="Every tool joined to every place">
			{#each tools as i (i)}{#each places as j (j)}<line class="new" pathLength="1" x1="30" y1={y(i, n)} x2="270" y2={y(j, m)} stroke="var(--bad)" stroke-width="2" />{/each}{/each}
			{#each tools as i (i)}<circle cx="30" cy={y(i, n)} r="9" fill="var(--ink)" />{/each}{#each places as j (j)}<circle cx="270" cy={y(j, m)} r="9" fill="var(--ink)" />{/each}
		</svg><span class="big">{n * m}</span> <span>joins to write and look after</span></div>
	<div><h4 class="cap">One shared edge</h4>
		<svg class="pic" viewBox="0 0 300 250" role="img" aria-label="Every tool and every place joined to one shared edge">
			{#each tools as i (i)}<line class="new" pathLength="1" x1="30" y1={y(i, n)} x2="150" y2={y(i, n)} stroke="var(--good)" stroke-width="2" />{/each}
			{#each places as j (j)}<line class="new" pathLength="1" x1="270" y1={y(j, m)} x2="150" y2={y(j, m)} stroke="var(--good)" stroke-width="2" />{/each}
			<rect x="143" y="6" width="14" height="238" rx="4" fill="var(--good)" />
			{#each tools as i (i)}<circle cx="30" cy={y(i, n)} r="9" fill="var(--ink)" />{/each}{#each places as j (j)}<circle cx="270" cy={y(j, m)} r="9" fill="var(--ink)" />{/each}
		</svg><span class="big">{n + m}</span> <span>joins to write and look after</span></div>
</div>

<style>
	.new { stroke-dasharray: 1; animation: draw 0.5s both; }
	@keyframes draw { from { stroke-dashoffset: 1; } }
</style>
