<!-- The steps of a flow as they are written, each marked with how it is doing. -->
<script lang="ts">
	import { INNER } from '../lib/inner';
	import { COMMANDS } from '../lib/parts';
	import type { Mark } from '../lib/play';
	import { ALL, bodies, INTEGRATE, LAST, LOOP, nameOf, PARALLEL, type Step, typeOf } from '../lib/write';
	import Io from './Io.svelte';
	import Self from './Steps.svelte';
	type View = { marks?: Record<string, Mark>; round?: number[]; missing?: Record<string, string[]>; quiet?: boolean; focus?: string; folded?: boolean; stated?: boolean };
	let { steps, view = {}, pre = '', depth = 0 }: { steps: Step[]; view?: View; pre?: string; depth?: number } = $props();
	const WITH: Record<string, string> = { [LAST]: 'Last', [ALL]: 'All', 'mock.v1.JudgeConfig': 'a judge', 'mock.v1.MergeConfig': 'a merger' };
	const SAYS: Record<string, string> = { now: 'working', ok: 'done', bad: 'failed', over: 'passed over' };
	// Stated: only what the step itself asks for, when it asks for anything.
	const needs = (s: Step) => [...(view.stated && s.requires?.length ? [] : (COMMANDS[typeOf(s)]?.requires ?? [])), ...(s.requires ?? [])];
	// Quiet: when a step achieves a condition, the type of its data is left out.
	const gives = (s: Step) => [...(view.quiet !== false && s.provides?.length ? [] : (COMMANDS[typeOf(s)]?.provides ?? [])), ...(s.provides ?? [])];
</script>

{#each steps as s, i (nameOf(s) + typeOf(s) + steps.slice(0, i).filter((x) => nameOf(x) === nameOf(s)).length)}
	{@const name = nameOf(s)}{@const id = pre + name}{@const type = typeOf(s)}{@const lacks = view.missing?.[name]}
	{@const state = lacks ? 'bad' : (view.marks?.[id] ?? '')}
	{#if type === PARALLEL}
		<div class="comb" data-k="c:{id}">
			<div class="cap"><b>Parallel</b> {name}</div>
			<div class="cols" style:--n={bodies(s).length - 1}>{#each bodies(s).slice(1) as branch}<div class="lane"><Self steps={branch} {view} {pre} {depth} /></div>{/each}</div>
		</div>
	{:else if type === LOOP}
		<div class="comb turn" data-k="c:{id}">
			<div class="cap"><b>Loop</b> {name}<span class="rounds">{#each { length: s.config.typedConfig.rounds } as _, i}<i class:on={view.round?.[depth] === i + 1}>{i + 1}</i>{/each}</span></div>
			<div class="flowcol"><Self steps={bodies(s)[0]} {view} {pre} depth={depth + 1} /></div>
		</div>
	{:else if INNER[type]}
		<div class="comb flow {state}" data-k="c:{id}" data-src={name}>
			<div class="cap"><b>A flow</b> {name}</div>
			{#if !view.folded}<div class="flowcol"><Self steps={INNER[type].spec.steps} {view} pre="{id}/" depth={depth} /></div>{/if}
			<Io gives={INNER[type].spec.provides} />
		</div>
	{:else}
		<div class="step {state}" class:focus={view.focus === name} data-k="s:{id}" data-src={name}>
			<header>
				<div style="display:block">{#if type === INTEGRATE}<b class="tag">Integrate</b>{' '}{/if}{name}{#if type === INTEGRATE}{' '}<span>with {WITH[s.config.typedConfig.with?.['@type'] ?? LAST] ?? 'a component'}</span>{/if}</div>
				<span>{lacks ? '' : (SAYS[state] ?? '')}</span>
			</header>
			<Io needs={needs(s)} gives={gives(s)} missing={lacks} />
		</div>
	{/if}
{/each}
