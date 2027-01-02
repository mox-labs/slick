<!-- The sheet with the five lines. -->
<script lang="ts">
	import { five } from '../lib/digest';
	let { from }: { from: string[] } = $props();
</script>

<div class="paper" data-k="paper"><h4>Monday’s digest</h4><ol>{#each five(from) as line}<li>{line}</li>{/each}</ol></div>
