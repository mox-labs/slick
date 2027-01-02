<!-- The cover: a flow running by itself, and a map of the book. -->
<script lang="ts">
	import { BOOK, CHAPTERS } from '../lib/book';
	import { place } from '../lib/place.svelte';
	import Hero from '../figures/Hero.svelte';
	const next = $derived(CHAPTERS.find((c) => !place.read.includes(c.id)) ?? CHAPTERS[0]);
</script>

<h1>The slick handbook</h1>
<p class="sub">How software gets put together from parts, checked before it runs, and kept in step while it does.</p>
<div class="stage"><Hero /></div>
<p class="prose">slick is a small language for saying how parts work together. You write which parts to use, what each one waits for and what holds when it is done. slick checks that nothing is missing, and then says, step by step, what can happen next.</p>
<p class="prose">The figures run slick itself, in your browser, apart from a few that only draw and say so. Play with them, break them, and open the code underneath. The parts inside are stand-ins: no model is called, and nothing is sent.</p>
<div class="bar"><a class="start" href="#{next.id}">{place.read.length ? `Go on with “${next.title}”` : 'Start reading'}</a></div>

<div class="map">
	{#each BOOK as part}
		<section>
			<h2>{part.title}</h2>
			<p>{part.line}</p>
			<ol>{#each part.chapters as c}<li class:read={place.read.includes(c.id)}><a href="#{c.id}"><b>{c.title}</b><span>{c.line}</span></a></li>{/each}</ol>
		</section>
	{/each}
</div>
<p class="fine prose">slick is an alpha and nothing is released yet. Composing and checking work today in three languages. Channels work inside one program, and some of their rules are still proposals. The last chapter says which.</p>

<style>
	h1 { margin-bottom: 14px; }
	.sub { max-width: 640px; margin-bottom: 30px; }
	.start { background: var(--touch); color: var(--on); text-decoration: none; padding: 12px 22px; border-radius: 8px; font-weight: 700; }
	.map { display: grid; gap: 44px; margin: 60px 0; }
	h2 { margin: 0 0 4px; }
	section p { color: var(--quiet); margin: 0 0 12px; }
	ol { list-style: none; padding: 0; margin: 0; display: grid; grid-template-columns: repeat(auto-fill, minmax(min(100%, 250px), 1fr)); gap: 10px; }
	li a { display: block; height: 100%; padding: 12px 14px; border: 1px solid var(--line); border-radius: 9px; color: var(--ink); text-decoration: none; line-height: 1.35; }
	li a:hover { border-color: var(--touch); }
	li.read a { border-color: var(--good); }
	li b, li span { display: block; }
	li span { color: var(--quiet); font-size: 15px; margin-top: 3px; }
</style>
