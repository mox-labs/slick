<!-- Six components that slick can't tell apart, each at work in a small flow. -->
<script lang="ts">
	import { flow, type Flow, integrate, MODEL, parallel, QUERY, ROWS, SEND, step, SURVEY } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	type Kind = 'command' | 'model' | 'judge' | 'monitor' | 'person' | 'flow';
	const KIND: Record<Kind, [string, string, string]> = {
		command: ['A command', 'Any program you can call. It asks for a snapshot in its manifest, and gives rows.', 'open-issues'],
		model: ['A model call', 'A prompt is a config. The model is handed the rows and gives text.', 'digest'],
		judge: ['A judge', 'It is handed several drafts and gives one answer. Used through Integrate, it can also see which branch each came from.', 'choose'],
		monitor: ['A monitor', 'It looks at what happened and says whether a rule holds. When it doesn’t, it leaves the outcome out, and nothing that waits for it can run.', 'monitor'],
		person: ['A person', 'To slick a person is a component that takes a while. The program that runs the flow does the asking and the waiting.', 'ask'],
		flow: ['A flow', 'A whole flow, used as one step. Here it has two writers and a judge inside.', 'drafts']
	};
	let kind = $state<Kind>('command'), bad = $state(false);
	const writer = (n: string, prompt: string) => step(n, MODEL, { prompt }, [], ['draft']);
	const MAKE: Record<Kind, () => Flow> = {
		command: () => flow('example.v1.Command', [ROWS], [step('survey', SURVEY), step('open-issues', QUERY, { where: 'open' })]),
		model: () => flow('example.v1.Model', ['digest-written'], [step('survey', SURVEY), step('open-issues', QUERY, { where: 'open' }), step('digest', MODEL, { prompt: 'five lines' }, [ROWS], ['digest-written'])]),
		judge: () => flow('example.v1.Judge', ['best'], [parallel('writers', [writer('ann', 'quite a long draft')], [writer('ben', 'short draft')]), integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'best')]),
		monitor: () => flow('example.v1.Monitor', ['shipped'], [step('run-tests', 'mock.v1.TestConfig', { failing: bad ? 3 : 0 }), step('monitor', 'mock.v1.MonitorConfig', { allow: 0 }), step('ship', SEND, {}, ['mock.v1.TestsPass'], ['shipped'])]),
		person: () => flow('example.v1.Person', ['sent'], [step('draft', MODEL, { prompt: 'a letter' }, [], ['letter']), step('ask', 'mock.v1.AskPersonConfig', { person: bad ? 'no' : 'yes' }, ['letter']), step('send', SEND, {}, ['letter', 'mock.v1.Approval'], ['sent'])]),
		flow: () => flow('example.v1.Folded', ['sent'], [step('drafts', 'mock.v1.DraftsConfig'), step('send', SEND, {}, ['best'], ['sent'])])
	};
	const f = $derived(MAKE[kind]());
</script>

<Bench flow={f} focus={KIND[kind][2]}>
	{#snippet controls()}
		<Pick bind:value={kind} options={Object.entries(KIND).map(([k, v]) => [k as Kind, v[0]])} onpick={() => (bad = false)} />
		{#if kind === 'monitor'}<Pick bind:value={bad} options={[[false, 'all tests pass'], [true, 'three tests fail']]} />
		{:else if kind === 'person'}<Pick bind:value={bad} options={[[false, 'the person says yes'], [true, 'the person says no']]} />{/if}
		<p class="kind">{KIND[kind][1]}</p>
	{/snippet}
</Bench>
