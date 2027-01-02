<!-- Three ways to wire a test to a release, side by side: a guess for each, and then slick runs all three. -->
<script lang="ts">
	import { play } from '../lib/play';
	import { pretty } from '../lib/program';
	import { flow, nameOf, SEND, step, type Step } from '../lib/write';
	import Io from '../ui/Io.svelte';
	import More from '../ui/More.svelte';
	import Moving from '../ui/Moving.svelte';
	import Pick from '../ui/Pick.svelte';
	import Say from '../ui/Say.svelte';
	let failing = $state(3), guess = $state<(boolean | undefined)[]>([]), ran = $state(false);
	const ship = (on: string) => step('ship', SEND, {}, [on], ['shipped']);
	const WAYS: { title: string; steps: (n: number) => Step[]; who: string; yes: string; no: string }[] = [
		{ title: 'The step claims it', steps: (n) => [step('test', 'mock.v1.TestConfig', { failing: n }, [], ['tests-pass']), ship('tests-pass')], who: 'The step says: when I am done, <code>tests-pass</code>.', yes: 'The test finished, so slick added <code>tests-pass</code>. Nobody read the report.', no: '' },
		{ title: 'The part fails', steps: (n) => [step('test', 'mock.v1.TestConfig', { failing: n, strict: true }, [], ['tests-pass']), ship('tests-pass')], who: 'The same claim, and the part fails when a test does.', yes: 'The part didn’t fail, so slick added <code>tests-pass</code>.', no: 'The part failed, so slick added nothing. The report is lost with it.' },
		{ title: 'A monitor says it', steps: (n) => [step('test', 'mock.v1.TestConfig', { failing: n }), step('monitor', 'mock.v1.MonitorConfig', { allow: 0 }), ship('mock.v1.TestsPass')], who: 'The monitor gives <code>TestsPass</code>, or leaves it out.', yes: 'The monitor read the report and gave <code>TestsPass</code>.', no: 'The monitor read the report and left <code>TestsPass</code> out. The report is still there.' }
	];
	const flows = $derived(WAYS.map((w) => flow('example.v1.Release', ['shipped'], w.steps(failing)))), runs = $derived(flows.map((f) => play(f)));
	const shipped = $derived(runs.map((r) => !r.result!.notEstablished.length)), ready = $derived([0, 1, 2].every((i) => guess[i] !== undefined));
	const right = $derived(shipped.filter((s, i) => s === guess[i]).length);
	const again = () => { guess = []; ran = false; };
</script>

<Pick label="The test will report" bind:value={failing} onpick={again} options={[[3, '3 of 40 failed'], [0, '0 of 40 failed']]} />
<Moving now={[failing, ran]}>
	<Say html={!ran ? (ready ? 'Now run all three.' : 'Does it ship? Say what you think, for each of the three.') : failing ? '<b>The first one shipped,</b> with three tests failing.' : 'All three shipped, as they should.'} tone={ran ? (failing ? 'bad' : 'good') : ''} />
	<div class="lanes">{#each WAYS as w, i}
		<div class="lane3"><h4 class="cap">{w.title}</h4><p class="fine">{@html w.who}</p>
			{#each flows[i].spec.steps as s (nameOf(s))}{@const m = ran ? runs[i].moments.at(-1)!.marks[nameOf(s)] : ''}<div class="step {m}"><header><div>{nameOf(s)}</div>{#if m}<span>{{ ok: 'done', bad: 'failed', over: 'passed over' }[m as string]}</span>{/if}</header><Io needs={s.requires} gives={nameOf(s) === 'monitor' ? ['mock.v1.TestsPass'] : s.provides} /></div>{/each}
			{#if ran}<p class="verdict" class:bad={shipped[i] === failing > 0}><b>{shipped[i] ? 'Shipped.' : 'Not shipped.'}</b> {@html shipped[i] ? w.yes : w.no}{#if guess[i] !== undefined && guess[i] !== shipped[i]}{' '}You expected otherwise.{/if}</p>
			{:else}<div class="bar"><button aria-pressed={guess[i] === true} onclick={() => (guess[i] = true)}>ships</button><button aria-pressed={guess[i] === false} onclick={() => (guess[i] = false)}>doesn’t</button></div>{/if}</div>
	{/each}</div>
</Moving>
<div class="bar steps">{#if ran}<button onclick={again}>Again</button><span>You had {right} of 3.</span>{:else}<button class="go" disabled={!ready} onclick={() => (ran = true)}>Run all three</button>{/if}</div>
<More title="The three flows, as slick reads them" text={() => flows.map(pretty).join('\n\n')} />

<style>
	.lanes { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 210px), 1fr)); gap: 16px; }
	.lane3 { display: flex; flex-direction: column; gap: 10px; min-width: 0; }
	.lane3 > * { margin: 0; }
	.verdict { padding: 10px 12px; border-radius: 8px; background: var(--goodw); font-size: 15px; }
	.verdict.bad { background: var(--badw); }
</style>
