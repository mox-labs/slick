<!-- The same program in three languages. Each of the files is run by `tools/check.ts`. -->
<script lang="ts">
	import py from '../code/host.py?raw';
	import rs from '../code/host.rs?raw';
	import ts from '../code/host.ts?raw';
	import Pick from '../ui/Pick.svelte';
	const CODE: Record<string, string> = { ts, py, rs };
	let lang = $state('ts');
</script>

<Pick bind:value={lang} options={[['ts', 'TypeScript'], ['py', 'Python'], ['rs', 'Rust']]} />
<!-- svelte-ignore a11y_no_noninteractive_tabindex -->
<pre tabindex="0">{CODE[lang].trim()}</pre>
<p class="fine" style="margin:12px 0 0">It prints <code>draft</code>, <code>best</code> and what was achieved. The two parts are stand-ins.</p>
