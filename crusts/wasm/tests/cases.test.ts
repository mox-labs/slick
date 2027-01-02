/**
 * The cases of the formal model, with its answers, played from TypeScript: `tests/cases.jsonl`, as
 * `tests/cases.rs` plays them. EVERY COMPONENT AND VALUE HERE IS A STAND-IN.
 */
import { expect, test } from 'bun:test';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Catalog, Channel, check, type Checked, CheckFailed, configOf, type Construct, type Due, type Frame, Run, typedStruct, type Typed } from '../slickit';

// The model's own JSON: a flow is R, P, I and B, a step is its kind `k`, its name `n` and what the kind has.
type Any = any;
const cases: Any[] = readFileSync(join(import.meta.dir, '../../../tests/cases.jsonl'), 'utf8').trim().split('\n').map((l) => JSON.parse(l));

const value = (v: unknown) => (v === null ? undefined : typedStruct('mock.v1.Said', { v }));
const said = (of: { value?: Typed }) => (of.value ? configOf(of.value).fields.v : null);
const frames = (pairs: [string, unknown][]): Frame[] => pairs.map(([name, v]) => ({ name, value: value(v) }));
const shown = (f: Frame) => [f.name, f.author ?? '', said(f)];
// The model writes two codes by the names they had before 2027-01-01.
const renamed: Record<string, string> = { 'exports-not-provided': 'unmet-provides', 'stated-twice': 'names-not-allowed' };
/**
 * A construct as `[step, index, frames or parts]`, and a fourth field `[id, why]` for the steps that added nothing.
 * What a flow used as a step was given has `null` for its index. A flow that has added nothing yet is left out.
 */
const tree = (c: Construct): unknown[] =>
	(c.parts ?? []).flatMap((p): unknown[] => {
		if (p.construct) return [[p.step ?? '', p.step ? p.index : null, tree(p.construct)]];
		const lost = [...(p.skipped ?? []).map((s) => [s.id, s.reason]), ...(p.passedOver ?? []).map((id) => [id, 'passed-over'])];
		const row = [p.step ?? '', 0, ((p.frames ?? []) as Frame[]).map(shown)];
		return lost.length ? [[...row, lost]] : p.frames ? [row] : [];
	});

function step(m: Any): object {
	const own: Any = { last: 'slick.v1alpha1.Last', all: 'slick.v1alpha1.All' };
	const typedConfig = {
		use: () => ({ '@type': m.T }),
		integrate: () => ({ '@type': 'slick.v1alpha1.Integrate', with: { '@type': own[m.with] ?? m.with.command } }),
		loop: () => ({ '@type': 'slick.v1alpha1.Loop', rounds: m.K, steps: m.B.map(step) }),
		parallel: () => ({ '@type': 'slick.v1alpha1.Parallel', branches: m.Bs.map((b: Any[]) => ({ steps: b.map(step) })) })
	}[m.k as 'use']();
	return { config: { name: m.n, typedConfig }, requires: m.Rs ?? [], provides: m.Ps ?? [] };
}
const document = (kind: string, name: string, spec: object) => JSON.stringify({ apiVersion: 'slick/v1alpha1', kind, metadata: { name }, spec });
const flow = (name: string, f: Any) => document('Flow', name, { config: name, requires: f.R, provides: f.P, conditions: f.I.map((c: string) => ({ name: c })), steps: f.B.map(step) });

function checked(catalog: Any, f: Any): Checked {
	const known = new Catalog();
	for (const [name, c] of Object.entries<Any>(catalog.commands)) known.add(document('Capability', name, { commands: [{ name: 'run', config: name, requires: c.R, provides: c.P }] }));
	for (const [name, used] of Object.entries(catalog.flows)) known.add(flow(name, used));
	return check(known, flow('Top', f));
}

const play: Record<string, (ask: Any, answer: Any) => void> = {
	check(ask, answer) {
		let found: string[] = [];
		try {
			checked(ask.catalog, ask.flow);
		} catch (e) {
			found = (e as CheckFailed).problems.map((p) => p.code);
		}
		expect(new Set(found)).toEqual(new Set(answer.problems.map((p: Any) => renamed[p[0]] ?? p[0])));
	},
	run(ask, answer) {
		const run = new Run(checked(ask.catalog, ask.flow), frames(ask.given));
		ask.calls.forEach(([call, id, attempt, wrote]: Any, i: number) => {
			const want = answer.states[i + 1];
			if (call === 'next') {
				const due = run.next()!;
				const wanted = want.due.find((d: Any) => d.id === due.id);
				expect(due.frames.map(shown)).toEqual(wanted.handed);
				if (due.construct) expect(tree(due.construct)).toEqual(wanted.shown);
			} else if (call === 'complete') run.complete({ id, attempt } as Due, frames(wrote));
			else if (call === 'skip') run.skip({ id, attempt } as Due, wrote ?? 'failed');
			else if (call === 'choose') run.choose({ id, attempt } as Due, wrote);
			else throw new Error(`the cases have no ${call} yet`);
			const result = run.result();
			expect({ construct: tree(result.construct), missed: result.passedOver, done: run.isDone }).toEqual({ construct: want.construct, missed: want.missed, done: want.done });
		});
	},
	live(ask, answer) {
		const names: string[] = ask.flows.map((f: Any) => f.name);
		const flows = ask.flows.map((f: Any) => {
			const [s] = f.B;
			return [f.name, checked({ commands: { C: { R: s.R, P: s.P } }, flows: {} }, { ...f, B: [{ k: 'use', n: s.n, T: 'C' }] })];
		});
		const channel = new Channel(Object.fromEntries(flows));
		expect([channel.circular.length === 0, channel.hints.map((p) => [p.code, p.flow, p.names])]).toEqual([answer.onward, answer.hints]);
		/** The work that is waiting, in the order of the flows and then of its places. */
		const waiting = () =>
			channel.waiting
				.map((work) => ({ work, flow: names.indexOf(work.flow), given: work.given.map(Number) }))
				.sort((a, b) => a.flow - b.flow || (a.given.map((g, i) => g - b.given[i]).find((d) => d) ?? 0));
		ask.turns.forEach(([turn, ...of]: Any, i: number) => {
			if (turn === 'post') channel.post(of[0], of[1], value(of[2]), of[3]);
			else
				for (let [first] = waiting(); first; [first] = waiting()) {
					channel.start(first.work);
					for (let due = channel.next(first.work); due; due = channel.next(first.work)) {
						if (due.id in (of[0] ?? {})) channel.skip(first.work, due, 'failed');
						else channel.complete(first.work, due, frames(ask.flows[first.flow].P.map((p: string) => [p, `${p}<${due!.frames.map(said).join(',')}>`])));
					}
				}
			expect({
				channel: channel.entries.map((e) => [e.author, e.name, said(e), e.about.map(Number)]),
				waiting: waiting().map((w) => [w.flow, w.given]),
				ends: channel.endings.map((e) => [e.work.flow, e.work.given!.map(Number), e.id, e.skipped ? `skipped: ${e.skipped.reason}` : 'wrote' in e ? 'wrote' : 'chose'])
			}).toEqual(answer.states[i]);
		});
	}
};

test('every case is here', () => expect(cases.length).toBe(45));
for (const { name, ask, answer } of cases) test(`the model's case: ${name}`, () => play[ask.do](ask, answer));
