<!-- The whole book in a column, with what has been read. -->
<script lang="ts">
	import { BOOK, CHAPTERS } from '../lib/book';
	import { forget, place } from '../lib/place.svelte';
	let { onpick }: { onpick?: () => void } = $props();
	const done = $derived(CHAPTERS.filter((c) => place.read.includes(c.id)).length);
</script>

<nav aria-label="Contents">
	<a class="name" href="#cover" onclick={(e) => { e.preventDefault(); history.pushState(null, '', location.pathname + location.search); place.id = ''; scrollTo(0, 0); onpick?.(); }}>The slick handbook</a>
	<div class="far"><div style:width="{(done / CHAPTERS.length) * 100}%"></div></div>
	<p>{done ? `${done} of ${CHAPTERS.length} read` : `${CHAPTERS.length} short chapters`}{#if done}<button onclick={forget}>forget</button>{/if}</p>
	{#each BOOK as part}
		<h2>{part.title}</h2>
		<ol>
			{#each part.chapters as c}
				<li class:read={place.read.includes(c.id)}><a href="#{c.id}" aria-current={place.id === c.id ? 'page' : undefined} onclick={() => onpick?.()}>{c.title}</a></li>
			{/each}
		</ol>
	{/each}
</nav>

<style>
	nav { padding: 22px 18px 60px; font-size: 15.5px; line-height: 1.3; }
	.name { font: 800 21px Alegreya, Georgia, serif; color: var(--ink); text-decoration: none; }
	.far { height: 5px; border-radius: 3px; background: var(--line); margin: 12px 0 6px; overflow: hidden; }
	.far div { height: 100%; background: var(--good); transition: width 0.5s; }
	p { font-size: 14px; color: var(--quiet); margin: 0; }
	p button { all: unset; cursor: pointer; text-decoration: underline; margin-left: 10px; }
	p button:focus-visible { outline: 3px solid var(--touch); }
	h2 { font: 700 14px 'Atkinson Hyperlegible', sans-serif; color: var(--quiet); margin: 24px 0 4px; }
	ol { list-style: none; margin: 0; padding: 0; }
	li { position: relative; padding-left: 16px; }
	/* A line with a stop for each chapter. It fills in as you read. */
	li::before { content: ''; position: absolute; left: 3px; top: 0; bottom: 0; border-left: 2px solid var(--line); }
	li:first-child::before { top: 15px; } li:last-child::before { bottom: calc(100% - 15px); }
	li::after { content: ''; position: absolute; left: 0; top: 11px; width: 8px; height: 8px; border-radius: 50%; background: var(--bg); box-shadow: inset 0 0 0 2px var(--quiet); }
	li.read::after { background: var(--good); box-shadow: none; }
	li a { display: block; padding: 6px 8px; border-radius: 6px; color: var(--ink); text-decoration: none; }
	li a:hover { background: var(--raised); }
	li a[aria-current] { background: var(--touchw); color: var(--touch); font-weight: 700; }
</style>
