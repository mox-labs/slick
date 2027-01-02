import './kernel';
import { Catalog, check as slickCheck, CheckFailed, type Checked, type Component, type Construct, type Due, type Frame, flat, type Problem, Run, type RunResult } from 'slickit';
import { INNER } from './inner';
import { SHELF, typed } from './parts';
import { type Flow, INTEGRATE, nameOf, typeOf, walk } from './write';

/** Text from slick, safe to show, with what it puts in backticks set as code. */
export const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/`([^`]+)`/g, '<code>$1</code>');
/** A step's id without its rounds: which step of the text it is. */
export const place = (id: string) => id.replace(/#r\d+/g, '');
const mark = (f: Frame): number => (f.value as any)?.value?.n ?? 0;
/** One frame, told apart from every other of the run. */
export const keyOf = (f: Frame) => `${f.name}:${f.author ?? ''}:${mark(f)}`;
export const condition = (name: string) => !name.includes('.');
export const short = (name: string) => name.split('.').pop()!.replace('model-call', 'text');

/** slick's own check, of a flow or of its text. */
export function check(f: Flow | string): { flow?: Checked; problems: Problem[] } {
	try {
		const catalog = new Catalog(...[...SHELF, ...Object.values(INNER)].map((m) => JSON.stringify(m)));
		return { flow: slickCheck(catalog, typeof f === 'string' ? f : JSON.stringify(f)), problems: [] };
	} catch (e) {
		if (e instanceof CheckFailed) return { problems: e.problems };
		return { problems: [{ code: 'bad-manifest', message: e instanceof Error ? e.message : String(e), step: '', flow: '', names: [] }] };
	}
}

export type Mark = 'now' | 'ok' | 'bad' | 'over' | '';
export type Moment = {
	how: 'start' | 'due' | 'done' | 'own' | 'end' | 'refused';
	due: Due[];
	/** The steps that gave up in this moment, and why. */
	lost: { name: string; why: string }[];
	/** The step slick did by itself, and what it chose. */
	by?: string;
	lit: Set<string>;
	construct: Construct;
	marks: Record<string, Mark>;
	round: number[];
};
export type Played = { flow: Flow; problems: Problem[]; moments: Moment[]; result?: RunResult };

/** The construct with only the frames that `keep` keeps, and no empty parts. */
export const prune = (c: Construct, keep: (f: Frame) => boolean): Construct => ({
	parts: (c.parts ?? []).map((p) => ({ ...p, construct: p.construct && prune(p.construct, keep), frames: ((p.frames ?? []) as Frame[]).filter(keep) })).filter((p) => p.construct || p.frames.length || p.skipped?.length || p.passedOver?.length)
});

/** Every moment of a run on slick's `Run`: what is being worked on, and the Construct as it then stands. */
export function play(flow: Flow, given: Frame[] = []): Played {
	const { flow: checked, problems } = check(flow);
	const nothing = { due: [], lost: [], lit: new Set<string>(), construct: {}, marks: {}, round: [] };
	if (!checked) return { flow, problems, moments: [{ ...nothing, how: 'refused' }] };
	const run = new Run(checked, given), built = new Map<string, Component>(), marks: Record<string, Mark> = {};
	const own = new Set(walk(flow.spec.steps).filter((s) => typeOf(s) === INTEGRATE && /Last|All/.test(s.config.typedConfig.with?.['@type'] ?? 'Last')).map(nameOf));
	const moments: Moment[] = [{ ...nothing, how: 'start', construct: run.result().construct }];
	let n = 0;
	const add = (m: Partial<Moment> & Pick<Moment, 'how'>) => moments.push({ ...nothing, construct: moments.at(-1)!.construct, ...m, marks: { ...marks } });
	for (let turn = 0; turn < 300; turn++) {
		const due: Due[] = [];
		for (let d = run.next(); d; d = run.next()) due.push(d);
		if (!due.length) break;
		const round = [...due[0].id.matchAll(/#r(\d+)/g)].map((m) => +m[1]), before = new Set(flat(run.result().construct).map(keyOf)), lost: Moment['lost'] = [];
		for (const d of due) marks[place(d.id)] = 'now';
		add({ how: 'due', due, round, lit: new Set(due.flatMap((d) => d.frames.map(keyOf))) });
		for (const d of due) {
			const key = JSON.stringify(d.step);
			if (!built.has(key)) built.set(key, typed.create(d.step.config.typedConfig));
			try {
				const out = (built.get(key)!(d.frames, d.construct) ?? []) as Frame[];
				for (const f of out) (f.value as any).value.n = ++n;
				run.complete(d, out);
				marks[place(d.id)] = 'ok';
			} catch (e) {
				const why = e instanceof Error ? e.message : String(e);
				run.skip(d, 'failed', why);
				marks[place(d.id)] = 'bad';
				lost.push({ name: d.step.config.name, why });
			}
		}
		// What slick's own integrators added comes a moment later, so that it can be seen.
		const now = run.result().construct, fresh = (f: Frame) => own.has(f.author ?? '') && !before.has(keyOf(f)), mine = flat(now).filter(fresh);
		add({ how: 'done', due, lost, round, construct: prune(now, (f) => !fresh(f)) });
		if (mine.length) {
			for (const f of mine) marks[f.author!] = 'ok';
			const chosen = new Set(mine.map(mark));
			add({ how: 'own', by: mine[0].author, round, construct: now, lit: new Set(flat(now).filter((f) => chosen.has(mark(f))).map(keyOf)) });
		}
	}
	const result = run.result();
	for (const id of result.passedOver) marks[place(id)] = 'over';
	add({ how: 'end', construct: result.construct });
	return { flow, problems, moments, result };
}
