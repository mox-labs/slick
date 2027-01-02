<!-- Something to open and read: a flow, a program, a record. -->
<script lang="ts">
	let { title, text }: { title: string; text: string | (() => string) } = $props();
	let open = $state(false), copied = $state(false);
	const body = $derived(open ? (typeof text === 'string' ? text : text()) : '');
	async function copy() {
		try { await navigator.clipboard.writeText(body); copied = true; setTimeout(() => (copied = false), 1400); } catch { /* The text can still be selected. */ }
	}
</script>

<details bind:open>
	<summary>{title}</summary>
	{#if open}<div class="in"><button onclick={copy}>{copied ? 'Copied' : 'Copy'}</button><!-- svelte-ignore a11y_no_noninteractive_tabindex --><pre tabindex="0">{body}</pre></div>{/if}
</details>

<style>
	.in { position: relative; }
	button { position: absolute; right: 8px; top: 8px; min-height: 36px; font-size: 14px; padding: 2px 11px; }
</style>
