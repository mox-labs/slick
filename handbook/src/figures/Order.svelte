<!-- Four steps to put in order. slick checks each order and runs the ones that pass. -->
<script lang="ts">
	import { flat, type Frame } from 'slickit';
	import { digest, type Name, NAMES, steps, WHAT } from '../lib/digest';
	import { wait } from '../lib/motion';
	import { COMMANDS } from '../lib/parts';
	import { check, esc, play } from '../lib/play';
	import { typeOf } from '../lib/write';
	import Io from '../ui/Io.svelte';
	import Chip from '../ui/Chip.svelte';
	import Moving from '../ui/Moving.svelte';
	import Say from '../ui/Say.svelte';
	let order = $state<Name[]>([...NAMES]), shown = $state.raw<Frame[]>([]), marks = $state<Record<string, string>>({}), note = $state<[string, '' | 'good' | 'bad']>();
	let token = 0;
	const S = steps(false), needs = (n: Name) => [...COMMANDS[typeOf(S[n])].requires, ...(S[n].requires ?? [])], gives = (n: Name) => COMMANDS[typeOf(S[n])].provides;
	const problems = $derived(check(digest(order, false)).problems);
	const words = $derived(note ?? (problems.length ? [problems.map((p) => esc(p.message)).join(' '), 'bad'] : ['<b>It fits.</b> Everything needed is given further up.', 'good']) as [string, '' | 'good' | 'bad']);
	const clear = () => { token++; note = undefined; marks = {}; shown = []; };
	function swap(i: number, j: number) { clear(); [order[i], order[j]] = [order[j], order[i]]; }
	/** slick doesn't start a flow that fails its check. A broken order is walked here by slick's own rule for passing a step over. */
	function walked(): { n: Name; ok: boolean; board: Frame[] }[] {
		if (!problems.length) return play(digest(order, false)).moments.filter((m) => m.how === 'done').map((m) => ({ n: m.due[0].step.config.name as Name, ok: true, board: flat(m.construct) }));
		let board: Frame[] = [];
		return order.map((n) => {
			const ok = needs(n).every((x) => board.some((f) => f.name === x));
			if (ok) board = [...board, ...gives(n).map((name) => ({ name, author: n }))];
			return { n, ok, board };
		});
	}
	async function run() {
		clear();
		const my = ++token, all = walked();
		note = ['Running.', ''];
		for (const e of all) {
			marks[e.n] = 'now'; await wait(520); if (my !== token) return;
			marks[e.n] = e.ok ? 'ok' : 'over'; shown = e.board; await wait(480); if (my !== token) return;
		}
		const over = all.filter((e) => !e.ok).map((e) => e.n);
		note = !over.length ? ['<b>The digest is on the board.</b>', 'good'] : over.includes('digest') ? ['<b>No digest.</b> slick would have refused to start this.', 'bad'] : [`<b>${over.join(' and ')}</b> had nothing to work on. slick would have refused to start this.`, 'bad'];
	}
	const SAYS: Record<string, string> = { now: 'working', ok: 'done', over: 'passed over' };
</script>

<Moving now={[order.join(), shown, Object.values(marks).join()]}>
	<Say html={words[0]} tone={words[1]} />
	<div class="two wide">
		<div>
			{#each order as n, i (n)}
				{@const lacks = problems.filter((p) => p.step === n).flatMap((p) => p.names)}
				<div class="step {marks[n] ?? (lacks.length ? 'bad' : '')}" data-k="s:{n}" data-src={n}>
					<header><div style="display:block">{n} <span>{SAYS[marks[n]] ?? WHAT[n]}</span></div><div><button class="sq" aria-label="Move {n} up" disabled={!i} onclick={() => swap(i, i - 1)}>↑</button><button class="sq" aria-label="Move {n} down" disabled={i === 3} onclick={() => swap(i, i + 1)}>↓</button></div></header>
					<Io needs={needs(n)} gives={gives(n)} missing={lacks} />
				</div>
			{/each}
		</div>
		<div>
			<div class="board"><h4>The board</h4><div class="list">{#each shown as f, i (f.name + f.author)}<Chip name={f.name} note={f.author} k="f:{f.name}{f.author}" by={f.author} />{:else}<span class="fine">Nothing yet.</span>{/each}</div></div>
			<div class="bar"><button class="go" onclick={run}>{problems.length ? 'Run it anyway' : 'Run it'}</button><button onclick={() => { clear(); order = [...NAMES]; }}>Put it back</button></div>
		</div>
	</div>
</Moving>
