<!-- One part, three questions: only the config changes. The issues are made up. -->
<script lang="ts">
	import { ISSUES } from '../lib/digest';
	import Moving from '../ui/Moving.svelte';
	import Pick from '../ui/Pick.svelte';
	import Say from '../ui/Say.svelte';
	type Issue = (typeof ISSUES)[number];
	const ASK: Record<string, [string, (i: Issue) => boolean, string]> = {
		open: ["state = 'open'", (i) => i[2] === 'open', 'Four rows'],
		stale: ["state = 'open' AND days > 90", (i) => i[2] === 'open' && i[3] > 90, 'Two rows'],
		closed: ["state = 'closed' AND days <= 30", (i) => i[2] === 'closed' && i[3] <= 30, 'One row']
	};
	let at = $state('open'), moved = $state(false);
	const [where, keep, count] = $derived(ASK[at]);
</script>

{#snippet row(i: Issue, out = false)}<div class="row" class:out data-k="i{i[0]}">#{i[0]} {i[1]}<small>{i[2]}, touched {i[3]} days ago</small></div>{/snippet}

<Pick bind:value={at} onpick={() => (moved = true)} options={[['open', 'Which are open?'], ['stale', 'Which are forgotten?'], ['closed', 'Which closed this month?']]} />
<Moving now={at}>
	<Say html={moved ? `${count} picked. Code changed: none.` : 'The question is one line beside the code. Ask another.'} />
	<div class="step" style="margin-bottom:18px"><header><div>query</div></header>
		<div class="io" style="grid-template-columns:56px 1fr"><span>config</span><code style="color:var(--touch)">SELECT … WHERE {where}</code><span>code</span><span>the same</span></div>
	</div>
	<div class="two">
		<div><h4 class="cap">Left in the snapshot</h4><div class="list">{#each ISSUES.filter((i) => !keep(i)) as i (i[0])}{@render row(i)}{/each}</div></div>
		<div><h4 class="cap">Picked</h4><div class="list">{#each ISSUES.filter(keep) as i (i[0])}{@render row(i, true)}{/each}</div></div>
	</div>
</Moving>
