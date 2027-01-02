<!-- Finding a part by description, on slick's own registry, and the function that its type builds. -->
<script lang="ts">
	import { SemanticExtensionRegistry } from 'slickit';
	import { COMMANDS, SHELF } from '../lib/parts';
	import { esc } from '../lib/play';
	import Moving from '../ui/Moving.svelte';
	const registry = new SemanticExtensionRegistry();
	for (const m of SHELF) registry.catalog.add(JSON.stringify(m));
	let words = $state('rows'), at = $state('recon.v1.QueryConfig');
	const found = $derived(registry.find(words)), types = $derived(found.flatMap((m) => m.spec!.commands!.map((c) => c.config!)));
	const chosen = $derived(types.includes(at) ? at : types[0]);
</script>

<label class="find">What do you need done?<input type="text" bind:value={words} autocomplete="off" /></label>
<div class="bar">{#each ['rows', 'text', 'person', 'rule', 'collects'] as w}<button onclick={() => (words = w)}>{w}</button>{/each}</div>
<Moving now={words}>
	<div class="two">
		<div><h4 class="cap">Found by description</h4>
			{#each found as m (m.metadata!.name)}
				<div class="step" data-k="m:{m.metadata!.name}"><header><div>{m.metadata!.name}</div></header><p class="fine" style="margin:4px 0 8px">{m.spec!.description}</p>
					<div class="bar" style="margin:0">{#each m.spec!.commands! as c}<button aria-pressed={c.config === chosen} onclick={() => (at = c.config!)}>{c.name}</button>{/each}</div></div>
			{:else}<p class="fine">Nothing on the shelf says that. Someone could write it.</p>{/each}
		</div>
		<div><h4 class="cap">Built by type</h4>{#if chosen}<!-- svelte-ignore a11y_no_noninteractive_tabindex --><pre tabindex="0"><mark>{chosen}</mark>{'\n\n'}{@html esc(COMMANDS[chosen].source)}</pre>{/if}</div>
	</div>
</Moving>
