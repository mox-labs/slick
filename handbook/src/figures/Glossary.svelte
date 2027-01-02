<!-- All the words, with the chapter that explains each. -->
<script lang="ts">
	import { CHAPTERS } from '../lib/book';
	import { GLOSSARY } from '../lib/glossary.svelte';
	import { inline } from '../lib/text';
	let find = $state('');
	const shown = $derived(GLOSSARY.filter((g) => `${g.term} ${g.says}`.toLowerCase().includes(find.trim().toLowerCase())));
</script>

<label class="find">Find a word<input type="text" bind:value={find} autocomplete="off" /></label>
<dl>{#each shown as g (g.term)}{@const c = CHAPTERS.find((x) => x.id === g.chapter)}<div><dt>{g.term}</dt><dd>{@html inline(g.says)}{#if c}{' '}<a href="#{c.id}">{c.title}</a>{/if}</dd></div>{:else}<p class="fine">No word here says that.</p>{/each}</dl>

<style>
	dl { margin: 14px 0 0; }
	dl > div { display: grid; grid-template-columns: 150px minmax(0, 1fr); gap: 4px 18px; padding: 11px 0; border-top: 1px solid var(--line); }
	dt { font-weight: 700; } dd { margin: 0; } a { color: var(--touch); }
	@media (max-width: 600px) { dl > div { grid-template-columns: minmax(0, 1fr); } }
</style>
