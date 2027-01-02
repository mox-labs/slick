/**
 * slickit: the Semantic, LLM-Interpretable Component Kit.
 *
 * A component declares the conditions it requires and provides. A flow composes components.
 * slick checks a flow before anything runs and says which step of a run is due; a host builds
 * the components and runs them. Flows can also be live on a channel, where they pick up what others
 * put there. This module is the kernel (`Catalog`, `check`, `Run`, `Channel`) and what a TypeScript host
 * needs around it (`TypedExtensionRegistry`, `SemanticExtensionRegistry`, `drive`, `driveChannel`).
 *
 * API `slick/v1alpha1`: it can still change.
 */
import type { EndingJson, EntryJson, WorkJson } from './gen/slick/v1alpha1/channel_pb';
import type { ProblemJson } from './gen/slick/v1alpha1/check_pb';
import type { ConstructJson, FrameJson, SkippedJson } from './gen/slick/v1alpha1/construct_pb';
import type { ManifestJson, SemanticExtensionConfigJson } from './gen/slick/v1alpha1/manifest_pb';
import type { DueJson, RunResultJson } from './gen/slick/v1alpha1/run_pb';
import * as native from './pkg/slickit_crust_wasm.js';

export const API = 'slick/v1alpha1';

// The messages are generated from the protos (`buf.gen.yaml`), where each field is described. They are in
// protobuf's JSON form, which leaves out a field that is empty: `Has` names those that are always there.
type Has<T, K extends keyof T> = T & Required<Pick<T, K>>;
/** An `Any` in JSON: a message with its type under `@type`, or `typedStruct(...)` for a type that has no proto. */
export type Typed = { '@type'?: string } & Record<string, unknown>;
export type Frame = Has<Omit<FrameJson, 'value'>, 'name'> & { value?: Typed };
export type SemanticExtensionConfig = Omit<SemanticExtensionConfigJson, 'config'> & { config: { name: string; typedConfig: Typed } };
export type Construct = ConstructJson;
export type Due = Omit<Has<DueJson, 'id' | 'attempt'>, 'step' | 'frames'> & { step: SemanticExtensionConfig; frames: Frame[] };
/** Why a host gives a step up. */
export type Reason = 'failed' | 'unanswered' | 'stopped';
export type Skipped = Has<SkippedJson, 'id' | 'attempt'> & { reason: Reason };
export type RunResult = Has<Omit<RunResultJson, 'skipped'>, 'flow' | 'construct' | 'established' | 'notEstablished' | 'passedOver'> & { skipped: Skipped[] };
export type Problem = Required<ProblemJson>;
export type Manifest = ManifestJson;
// A place on a channel is a number here. protobuf's JSON writes one as a string, and slick reads both.
export type Entry = Has<Omit<EntryJson, 'value' | 'sequence' | 'about'>, 'author' | 'name'> & { sequence: number; about: number[]; value?: Typed };
export type Work = { flow: string; given: number[] };
export type Ending = Has<Omit<EndingJson, 'work' | 'skipped'>, 'id'> & { work: Work; skipped?: Skipped };

/** A construct read flat: every frame of it, in the order they were added. */
export const flat = (c: Construct): Frame[] => (c.parts ?? []).flatMap((p) => (p.construct ? flat(p.construct) : ((p.frames ?? []) as Frame[])));

/** A manifest was not read, or a flow did not pass the check. */
export class CheckFailed extends Error {
	constructor(readonly problems: Problem[]) {
		super(problems.map((p) => `${p.code}: ${p.message}`).join('; '));
	}
}
/** A call of a run was refused. A refused call changes nothing in the run. */
export class Refused extends Error {
	constructor(readonly code: string, readonly id: string, readonly names: string[], message: string) {
		super(`${code}: ${message}`);
	}
}

/** A type URL without its prefix: two type URLs are the same when this is the same. */
export const bare = (typeUrl: string) => typeUrl.slice(typeUrl.lastIndexOf('/') + 1);

/** A config, or a frame's value, of a type that has no proto: xDS's `TypedStruct`. */
export const typedStruct = (typeUrl: string, value: Record<string, unknown>) => ({ '@type': 'type.googleapis.com/xds.type.v3.TypedStruct', typeUrl, value });

/** The type URL, without its prefix, and the fields of a typed config, written as its own message or through a `TypedStruct`. */
export function configOf(typedConfig: Record<string, unknown>): { type: string; fields: Record<string, unknown> } {
	const { '@type': type = '', ...fields } = typedConfig as { '@type'?: string } & Record<string, unknown>;
	if (bare(type) !== 'xds.type.v3.TypedStruct') return { type: bare(type), fields };
	return { type: bare(String(fields.typeUrl ?? fields.type_url ?? '')), fields: (fields.value ?? {}) as Record<string, unknown> };
}

const problem = (p: ProblemJson): Problem => ({ step: '', flow: '', names: [], ...(p as Has<ProblemJson, 'code' | 'message'>) });
const work = (w: WorkJson): Work => ({ flow: w.flow!, given: w.given!.map(Number) });

function checked<T>(call: () => T): T {
	try {
		return call();
	} catch (thrown) {
		if (typeof thrown !== 'string') throw thrown;
		if (!thrown.startsWith('{')) throw new Error(thrown);
		// A message arrives in protobuf's JSON form, which leaves out a field that is empty.
		const { problems, refusal } = JSON.parse(thrown);
		throw problems ? new CheckFailed(problems.map(problem)) : new Refused(refusal.code, refusal.id ?? '', refusal.names ?? [], refusal.message);
	}
}

/** The manifests a flow is checked against. Each is JSON text. */
export class Catalog {
	readonly native = new native.Catalog();
	constructor(...manifests: string[]) {
		for (const text of manifests) this.add(text);
	}
	/** Throws `CheckFailed`. */
	add(manifest: string): void {
		checked(() => this.native.add(manifest));
	}
}

/** A flow that passed the check. */
export class Checked {
	constructor(readonly native: native.Checked) {}
	/** Every step a host will be handed, at any depth. */
	get steps(): SemanticExtensionConfig[] {
		return JSON.parse(this.native.steps());
	}
}

/** Checks a flow, as JSON text, against a catalog. Throws `CheckFailed`. */
export const check = (catalog: Catalog, flow: string) => new Checked(checked(() => native.check(catalog.native, flow)));

/** One run of a flow: the component protocol. Each call that changes something throws `Refused`. */
export class Run {
	private readonly native: native.Run;
	/** `start`: begins a run from the frames the flow is given. */
	constructor(flow: Checked, given: Frame[] = []) {
		this.native = checked(() => native.Run.start(flow.native, JSON.stringify(given)));
	}
	/** Hands out a step that is due, the one written first, or nothing when no step is due. */
	next(): Due | undefined {
		const text = this.native.next();
		return text === undefined ? undefined : { frames: [], ...JSON.parse(text) };
	}
	/** Ends the step with the data frames its command wrote. slick adds the frames of the conditions the step achieves. */
	complete(due: Due, wrote: Frame[]): void {
		checked(() => this.native.complete(due.id, due.attempt, JSON.stringify(wrote)));
	}
	/** Ends the step by choosing among `due.frames`, by their places. The conditions the step achieves carry the values chosen. */
	choose(due: Due, places: number[]): void {
		checked(() => this.native.choose(due.id, due.attempt, JSON.stringify(places)));
	}
	/** Puts the step back as due. The attempt before it can no longer answer. */
	retry(due: Due): void {
		checked(() => this.native.retry(due.id, due.attempt));
	}
	/** Gives the step up: it ends with nothing added. The reason, and what the host says about it in `message`, are kept in the result. */
	skip(due: Due, reason: Reason, message = ''): void {
		checked(() => this.native.skip(due.id, due.attempt, reason, message));
	}
	/** Whether the run is over: every step has ended or been passed over. */
	get isDone(): boolean {
		return this.native.is_done();
	}
	result(): RunResult {
		const { construct, ...rest } = JSON.parse(this.native.result());
		return { established: [], notEstablished: [], skipped: [], passedOver: [], ...rest, construct: construct ?? {} };
	}
}

/**
 * A channel with flows live on it. It keeps every entry put on it. What belongs together is work for a
 * flow, once, and what the flow provides goes on the channel. The calls of a run take the work first.
 * Each call that changes something throws `Refused`.
 */
export class Channel {
	private readonly native: native.Channel;
	/** Opens flows on a new channel, each under its name here. Throws `CheckFailed`. */
	constructor(flows: Record<string, Checked>) {
		const opened = new native.Flows();
		for (const [name, flow] of Object.entries(flows)) opened.add(name, flow.native);
		this.native = checked(() => opened.open());
	}
	/** Puts an entry on the channel for anyone who is not a flow here, and gives its place. `about` has the places of the entries it is about. */
	post(author: string, name: string, value?: Typed, about: number[] = []): number {
		return checked(() => this.native.post(author, name, value && JSON.stringify(value), JSON.stringify(about)));
	}
	get entries(): Entry[] {
		return JSON.parse(this.native.entries()).map((e: EntryJson) => ({ author: '', ...e, sequence: Number(e.sequence ?? 0), about: (e.about ?? []).map(Number) }));
	}
	/** How every step that ended did so, in order. */
	get endings(): Ending[] {
		return JSON.parse(this.native.endings()).map((e: EndingJson) => ({ ...e, work: work(e.work!) }));
	}
	/** The work that is waiting to be started, oldest first. */
	get waiting(): Work[] {
		return JSON.parse(this.native.waiting()).map(work);
	}
	/** The flows that feed each other in a circle, and those that get something from them: these may not stop by themselves. */
	get circular(): string[] {
		return JSON.parse(this.native.circular());
	}
	/** Names a flow requires before the one they come from. Nothing is refused for it. */
	get hints(): Problem[] {
		return JSON.parse(this.native.hints()).map(problem);
	}
	get steps(): SemanticExtensionConfig[] {
		return JSON.parse(this.native.steps());
	}
	start(work: Work): void {
		checked(() => this.native.start(JSON.stringify(work)));
	}
	next(work: Work): Due | undefined {
		const text = checked(() => this.native.next(JSON.stringify(work)));
		return text === undefined ? undefined : { frames: [], ...JSON.parse(text) };
	}
	complete(work: Work, due: Due, wrote: Frame[]): void {
		checked(() => this.native.complete(JSON.stringify(work), due.id, due.attempt, JSON.stringify(wrote)));
	}
	choose(work: Work, due: Due, places: number[]): void {
		checked(() => this.native.choose(JSON.stringify(work), due.id, due.attempt, JSON.stringify(places)));
	}
	retry(work: Work, due: Due): void {
		checked(() => this.native.retry(JSON.stringify(work), due.id, due.attempt));
	}
	skip(work: Work, due: Due, reason: Reason, message = ''): void {
		checked(() => this.native.skip(JSON.stringify(work), due.id, due.attempt, reason, message));
	}
}

/**
 * What a host runs for a step, built from the step's config: it is handed the frames the step
 * requires, and after them their construct if the step integrates, and returns the data frames its
 * command wrote. One that integrates and hands back only frames it was handed has chosen them, and
 * nothing is made anew. Plain or async. PROPOSED, not settled:
 * slick's API does not define what a component is in a language.
 */
export type Component = (frames: Frame[], construct?: Construct) => Frame[] | void | Promise<Frame[] | void>;

/** A config's type URL to what builds an extension from a typed extension config. */
export class TypedExtensionRegistry<T = Component> {
	private readonly builders = new Map<string, (config: Record<string, unknown>) => T>();
	register(typeUrl: string, build: (config: Record<string, unknown>) => T): this {
		this.builders.set(bare(typeUrl), build);
		return this;
	}
	/** Builds from a typed config, written as its own message or through a `TypedStruct`. Whatever the builder throws for a config it refuses is thrown here. */
	create(typedConfig: Record<string, unknown>): T {
		const { type, fields } = configOf(typedConfig);
		const build = this.builders.get(type);
		if (!build) throw new Error(`nothing is registered for the config type ${type}`);
		return build(fields);
	}
}

/**
 * The components a host has: what each one is, in its manifest's words, and what builds it. It
 * is Envoy's registry with a different lookup. A `TypedExtensionRegistry` is asked by a config's
 * type URL, when a step is built. This one is asked by description, by whoever composes a flow,
 * and composes the typed one: a config written for a component that was found is built through
 * `typed`.
 */
export class SemanticExtensionRegistry {
	constructor(readonly catalog = new Catalog(), readonly typed = new TypedExtensionRegistry<Component>()) {}
	/**
	 * The manifests of the components whose descriptions, the component's and its commands', hold
	 * every word of `description`, in any case, in the order they were added. With no word, all
	 * of them.
	 *
	 * PROPOSED (12-20), not settled. Settled: the lookup is by description now and by semantic
	 * similarity later. Not settled: what is handed back, and how a description is matched.
	 */
	find(description = ''): Manifest[] {
		return JSON.parse(this.catalog.native.find(description));
	}
}

type Calls = Pick<Run, 'next' | 'complete' | 'choose' | 'retry' | 'skip'>;
type Options = { retries?: number; failed?: (due: Due, why: unknown) => void };

const build = (steps: SemanticExtensionConfig[], typed: TypedExtensionRegistry<Component>) => new Map(steps.map((step) => [JSON.stringify(step), typed.create(step.config.typedConfig)]));

/**
 * The places of the frames a step that integrates handed back, when all it answered with are frames it
 * was handed. Of two that say the same, the older.
 */
function chosen(due: Due, wrote: Frame[]): number[] | undefined {
	if (!due.construct || !wrote.length) return;
	const handed: (string | undefined)[] = due.frames.map((f) => JSON.stringify(f));
	const places = wrote.map((f) => {
		const at = handed.indexOf(JSON.stringify(f));
		handed[at] = undefined;
		return at;
	});
	return places.includes(-1) ? undefined : places;
}

/** Runs the steps of one run until none is due. Those that are due at once run together. */
async function steps(built: Map<string, Component>, run: Calls, opts: Options): Promise<void> {
	for (;;) {
		const all: Due[] = [];
		for (let due = run.next(); due; due = run.next()) all.push(due);
		if (!all.length) return;
		await Promise.all(
			all.map(async (due) => {
				const component = built.get(JSON.stringify(due.step))!;
				try {
					const wrote = (await component(due.frames, due.construct)) ?? [], places = chosen(due, wrote);
					places ? run.choose(due, places) : run.complete(due, wrote);
				} catch (why) {
					due.attempt <= (opts.retries ?? 0) ? run.retry(due) : run.skip(due, 'failed', why instanceof Error ? why.message : String(why));
					opts.failed?.(due, why);
				}
			})
		);
	}
}

/**
 * Runs a checked flow to its result. Every step's component is built from its config before
 * anything runs, so a config type nothing is registered for fails here. The steps that are due
 * at once run together. A step whose component throws, or answers with what the step cannot
 * take, is retried up to `retries` times and then skipped as `failed`, with the error's text, and
 * `failed` is told each time.
 */
export async function drive(flow: Checked, typed: TypedExtensionRegistry<Component>, given: Frame[] = [], opts: Options = {}): Promise<RunResult> {
	const built = build(flow.steps, typed);
	const run = new Run(flow, given);
	await steps(built, run, opts);
	return run.result();
}

/**
 * Does the work that is waiting on a channel until none is, and says how many runs that took. All the
 * work that waits at once runs together. Flows that feed each other may never stop, so it starts no more
 * than `most` runs. A step that fails is retried and then skipped, as in `drive`.
 */
export async function driveChannel(channel: Channel, typed: TypedExtensionRegistry<Component>, opts: Options & { most: number }): Promise<number> {
	const built = build(channel.steps, typed);
	let runs = 0;
	for (;;) {
		const waiting = channel.waiting.slice(0, Math.max(0, opts.most - runs));
		if (!waiting.length) return runs;
		runs += waiting.length;
		for (const work of waiting) channel.start(work);
		const calls = (work: Work): Calls => ({
			next: () => channel.next(work),
			complete: (due, wrote) => channel.complete(work, due, wrote),
			choose: (due, places) => channel.choose(work, due, places),
			retry: (due) => channel.retry(work, due),
			skip: (due, reason, message) => channel.skip(work, due, reason, message)
		});
		await Promise.all(waiting.map((work) => steps(built, calls(work), opts)));
	}
}
