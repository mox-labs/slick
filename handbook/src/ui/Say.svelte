<!-- What a figure has to say about what the reader just did. `html` may hold <b>, <b class="n"> and <code>. -->
<script lang="ts">
	let { html, tone = '' }: { html: string; tone?: '' | 'good' | 'bad' } = $props();
</script>

<p class="say {tone}" aria-live="polite">{@html html}</p>
