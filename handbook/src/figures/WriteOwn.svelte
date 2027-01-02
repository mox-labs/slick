<!-- A flow to change, checked as you type and run when it passes. -->
<script lang="ts">
	import { COMMANDS } from '../lib/parts';
	import { esc } from '../lib/play';
	import { pretty } from '../lib/program';
	import { ALL, flow, type Flow, INTEGRATE, integrate, LAST, loop, LOOP, MODEL, PARALLEL, parallel, SEND, step, walk } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import More from '../ui/More.svelte';
	const draft = (n: string, prompt: string, ...needs: string[]) => step(n, MODEL, { prompt }, needs, ['draft']);
	const START: Record<string, [string, Flow]> = {
		three: ['Three drafts and a judge', flow('example.v1.Mine', ['best'], [parallel('writers', [draft('ann', 'quite a long draft')], [draft('ben', 'short draft')], [draft('cy', 'a middling draft')]), integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'best')])],
		improve: ['A draft, improved twice', flow('example.v1.Mine', ['draft'], [draft('first', 'first draft'), loop('improve', 2, draft('revise', 'revised', 'draft'))])],
		every: ['Choose every round', flow('example.v1.Mine', ['best'], [step('start', MODEL, { prompt: 'start' }, [], ['best']), loop('again', 2, parallel('writers', [draft('ann', 'ann', 'best')], [draft('ben', 'ben', 'best')]), integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'best'))])],
		monitor: ['Tests, a monitor, a release', flow('example.v1.Mine', ['shipped'], [step('run-tests', 'mock.v1.TestConfig', { failing: 0 }), step('monitor', 'mock.v1.MonitorConfig', { allow: 0 }), step('ship', SEND, {}, ['mock.v1.TestsPass'], ['shipped'])])]
	};
	const KEPT = 'slick-handbook-flow';
	const kept = () => { try { return localStorage.getItem(KEPT); } catch { return null; } };
	let text = $state(kept() ?? pretty(START.three[1]));
	$effect(() => { try { localStorage.setItem(KEPT, text); } catch { /* Only a convenience. */ } });
	let good = START.three[1];
	const read = $derived.by((): { flow: Flow; error: string } => {
		try {
			const f = JSON.parse(text) as Flow;
			if (!Array.isArray(f.spec?.steps) || !f.metadata?.name) throw new Error('it needs a name and a list of steps.');
			const all = walk(f.spec.steps);
			if (all.some((s) => !s.config.name || !s.config.typedConfig['@type'])) throw new Error('each step needs a config with a name and a typedConfig with an @type.');
			if (all.some((s) => +s.config.typedConfig.rounds > 12)) throw new Error('this page plays up to 12 rounds.');
			f.spec.provides ??= []; f.spec.conditions ??= [];
			good = f;
			return { flow: f, error: '' };
		} catch (e) { return { flow: good, error: e instanceof Error ? e.message : String(e) }; }
	});
	const parts = [...Object.values(COMMANDS).map((c) => `${c.type}\n  ${c.description}\n  needs ${c.requires.join(', ') || 'nothing'}   gives ${c.provides.join(', ')}`), `${PARALLEL}   branches\n${LOOP}       rounds, steps\n${INTEGRATE}  with: ${LAST}, ${ALL}, or any config above`].join('\n\n');
</script>

<div class="bar">{#each Object.values(START) as [title, f]}<button onclick={() => (text = pretty(f))}>{title}</button>{/each}</div>
<label class="fine">The flow. Change anything.<textarea bind:value={text} spellcheck="false" autocapitalize="off" rows="18"></textarea></label>
<Bench flow={read.flow} line={() => (read.error ? [`Not a flow yet: ${esc(read.error)}`, 'bad'] : undefined)} />
<More title="The parts you can use" text={parts} />
