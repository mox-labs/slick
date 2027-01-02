<script lang="ts">
	import { CHAPTERS } from './lib/book';
	import { finish, place } from './lib/place.svelte';
	import Chapter from './ui/Chapter.svelte';
	import Contents from './ui/Contents.svelte';
	import Cover from './ui/Cover.svelte';
	import TermCard from './ui/TermCard.svelte';
	const at = $derived(CHAPTERS.findIndex((c) => c.id === place.id)), now = $derived(CHAPTERS[at]), next = $derived(CHAPTERS[at + 1]), before = $derived(CHAPTERS[at - 1]);
	const first = $derived(now && now.part.chapters[0].id === now.id);
	let menu = $state(false);
	/** A chapter is read when its end has been seen. */
	const seen = (node: HTMLElement) => {
		const id = place.id, o = new IntersectionObserver(([e]) => { if (e.isIntersecting && scrollY > 200) finish(id); });
		o.observe(node);
		return () => o.disconnect();
	};
</script>

<div class="book">
	<aside class:open={menu}><Contents onpick={() => (menu = false)} /></aside>
	<div class="top"><button onclick={() => (menu = !menu)} aria-expanded={menu}>{menu ? 'Close' : 'Contents'}</button><span>{now?.title ?? 'The slick handbook'}</span></div>
	<main>
		{#if now}
			{#key now.id}
				<header>
					<p class="where">{now.part.title}{#if first}. {now.part.line}{/if}</p>
					<h1>{now.title}</h1>
					<p class="sub">{now.line}</p>
				</header>
				<Chapter id={now.id} />
				<footer {@attach seen}>
					{#if before}<a href="#{before.id}"><small>Back</small>{before.title}</a>{/if}
					{#if next}<a class="next" href="#{next.id}"><small>{next.part.id === now.part.id ? 'Next' : `Next part: ${next.part.title}`}</small>{next.title}</a>{/if}
				</footer>
			{/key}
		{:else}<Cover />{/if}
	</main>
</div>
<TermCard />

<style>
	.book { display: grid; grid-template-columns: 290px minmax(0, 1fr); max-width: 1380px; margin: auto; }
	aside { position: sticky; top: 0; height: 100vh; overflow-y: auto; border-right: 1px solid var(--line); }
	main { padding-block: clamp(36px, 6vw, 76px) 90px; padding-left: max(clamp(16px, 5vw, 72px), env(safe-area-inset-left, 0px)); padding-right: max(clamp(16px, 4vw, 56px), env(safe-area-inset-right, 0px)); max-width: 1090px; }
	header { margin-bottom: 30px; }
	.where { color: var(--quiet); font-size: 16px; margin-bottom: 10px; }
	.sub { margin: 12px 0 0; max-width: 640px; }
	.top { display: none; }
	footer { display: flex; flex-wrap: wrap; gap: 14px; margin-top: 64px; }
	footer a { flex: 1 1 240px; border: 1px solid var(--line); border-radius: 10px; padding: 14px 18px; color: var(--ink); text-decoration: none; font: 800 22px/1.15 Alegreya, Georgia, serif; }
	footer a small { display: block; font: 400 15px 'Atkinson Hyperlegible', sans-serif; color: var(--quiet); margin-bottom: 4px; }
	footer a.next { text-align: right; border-color: var(--touch); }
	footer a:hover { background: var(--raised); }
	@media (max-width: 1020px) {
		.book { grid-template-columns: minmax(0, 1fr); }
		.top { display: flex; gap: 12px; align-items: center; position: sticky; top: env(safe-area-inset-top, 0px); z-index: 12; background: var(--bg); border-bottom: 1px solid var(--line); padding: 7px max(16px, env(safe-area-inset-right, 0px)) 7px max(16px, env(safe-area-inset-left, 0px)); font-size: 15px; color: var(--quiet); }
		.top button { min-height: 40px; }
		aside { display: none; }
		aside.open { display: block; position: fixed; inset: 56px 0 0; height: auto; z-index: 11; background: var(--bg); border: 0; }
	}
</style>
