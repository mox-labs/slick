<!-- recon's manifest next to a step that uses it: who reads each line. -->
<script lang="ts">
	import { SHELF } from '../lib/parts';
	import { QUERY, step } from '../lib/write';
	const M = SHELF.find((m) => m.metadata!.name === 'recon.v1.Recon')!, q = M.spec!.commands!.find((c) => c.config === QUERY)!;
	const use = step('open-issues', QUERY, { where: 'open' }, [], ['open-issues-selected']);
	type Line = [text: string, about?: string];
	const MANIFEST: Line[] = [
		['apiVersion: slick/v1alpha1', 'The version of slick’s own file format. slick reads it first, and refuses a version it doesn’t know.'],
		['kind: Capability', 'What sort of file this is. A component is a Capability. A flow is a Flow.'],
		['metadata:'], [`  name: ${M.metadata!.name}`, 'The component’s name. Problems and search results use it. A flow never does: it finds a command by its config type.'],
		['spec:'], [`  description: ${M.spec!.description}`, 'Read by whoever is looking for a part, a person or a model. slick searches it and never interprets it.'],
		['  commands:'], ['    - name: survey …', 'The other command of the same component. One file has them all.'],
		[`    - name: ${q.name}`, 'What the command is called, for people.'], [`      description: ${q.description}`, 'The same as above, for this one command.'],
		[`      config: ${q.config}`, 'The type of the config this command takes. A step that writes this type gets this command.'],
		[`      requires: [${q.requires!.join(', ')}]`, 'What every use of the command needs, as types. The check reads it, and the step is handed it.'],
		[`      provides: [${q.provides!.join(', ')}]`, 'What the command can give, as types. Data of any other type is refused.']
	];
	const STEP: Line[] = [
		['config:'], [`  name: ${use.config.name}`, 'The step’s name in this flow. It is on every frame the step makes.'],
		['  typedConfig:'], [`    "@type": ${QUERY}`, 'Which config this is. It is the same name as on the left, and that is the only link between the two.'],
		['    where: open', 'The settings for this one use. They belong to the component. slick passes them on and doesn’t read them.'],
		[`provides: [${use.provides![0]}]`, 'What it means here when this step is done. Only the flow can know that, so it is not on the left.']
	];
	let at = $state('m10');
	const about = $derived((at[0] === 'm' ? MANIFEST : STEP)[+at.slice(1)][1]);
	const pair = $derived(at === 'm10' ? 's3' : at === 's3' ? 'm10' : '');
</script>

{#snippet sheet(lines: Line[], id: string)}
	<div class="file">{#each lines as [text, says], i}{#if says}<button aria-pressed={at === id + i} class:pair={pair === id + i} onclick={() => (at = id + i)}>{text}</button>{:else}<span>{text}</span>{/if}{/each}</div>
{/snippet}

<p class="say" aria-live="polite">{about}</p>
<div class="two">
	<div><h4 class="cap">The manifest, once for the component</h4>{@render sheet(MANIFEST, 'm')}</div>
	<div><h4 class="cap">A step, once for each use</h4>{@render sheet(STEP, 's')}</div>
</div>
<p class="fine" style="margin:14px 0 0">Written as YAML here, because it is easier to read. slick’s libraries read JSON.</p>

<style>
	.file { background: var(--card); border: 1px solid var(--line); border-radius: 8px; padding: 10px; font: 13.5px/1.5 'IBM Plex Mono', monospace; }
	.file > * { display: block; width: 100%; text-align: left; white-space: pre-wrap; overflow-wrap: anywhere; padding: 3px 8px; min-height: 0; border: 0; border-radius: 5px; background: none; color: var(--ink); font: inherit; }
	.file button { cursor: pointer; text-decoration: underline dotted var(--touch); text-underline-offset: 4px; }
	.file button[aria-pressed='true'] { background: var(--touch); color: var(--on); }
	.file button.pair { background: var(--touchw); }
</style>
