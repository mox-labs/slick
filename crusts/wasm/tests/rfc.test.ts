/**
 * Runs two flows, the issue digest and the review panel, from TypeScript, and checks each run against
 * the table of RFC-0002, where both flows were first printed.   bun test
 *
 * The documents are in the repo's `tests/manifests/`, which `tests/rfc.rs` describes.
 *
 * EVERY COMPONENT HERE IS A STAND-IN, not the gnx component, and every value is a `TypedStruct`,
 * as a value with no proto is.
 */
import { expect, test } from 'bun:test';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Channel, check, type Checked, CheckFailed, configOf, drive, driveChannel, flat, type Frame, Refused, Run, SemanticExtensionRegistry, TypedExtensionRegistry, typedStruct } from '../slickit';

const document = (name: string) => readFileSync(join(import.meta.dir, '../../../tests/manifests', `${name}.json`), 'utf8');
const manifests = ['recon.v1.Recon', 'matrix.v1.model-step', 'guild.v1.Guild', 'matrix.v1.AgentStep'].map(document);
const digest = document('gnx.v1.IssueDigest');
const review = document('guild.v1.ArchitectureReview');

/** A frame whose value has no proto: a `TypedStruct` of the type the frame names. */
const frame = (name: string, fields: Record<string, unknown>): Frame => ({ name, value: typedStruct(name, fields) });

/**
 * A host's registry: the manifests, with the issue digest given a `config` type so that it can
 * be used as a step, and stand-in components. `failures` is how many times a query throws first.
 */
function standIns(verdicts: Record<string, string> = {}, failures = 0): SemanticExtensionRegistry {
	const registry = new SemanticExtensionRegistry();
	const asStep = JSON.parse(digest);
	asStep.spec.config = 'gnx.v1.IssueDigestConfig';
	for (const manifest of [...manifests, JSON.stringify(asStep)]) registry.catalog.add(manifest);
	registry.typed
		.register('recon.v1.SurveyConfig', (c) => () => [frame('type.googleapis.com/recon.v1.SurveyDocument', { archive: c.mission })])
		.register('recon.v1.QueryConfig', (c) => () => {
			if (failures-- > 0) throw new Error('archive busy');
			return [frame('recon.v1.QueryRows', { rows: [{ asked: c.sql }] })];
		})
		.register('matrix.v1.ModelStepConfig', (c) => () => [frame('matrix.v1.model-call', { text: `[no model called] ${c.prompt}` })])
		.register('matrix.v1.AgentStepConfig', (c) => async (frames) => [frame('matrix.v1.AgentResponse', { agent: c.agent, verdict: verdicts[String(c.agent)] ?? null, read: frames.map((f) => f.name) })])
		.register('guild.v1.TallyConfig', () => (frames) => {
			const approve = frames.filter((f) => configOf(f.value!).fields.verdict === 'approve').length;
			const rest = approve === frames.length ? frame('guild.v1.Unanimity', {}) : frame('guild.v1.Dispute', { dissent: frames.length - approve });
			return [frame('guild.v1.Consensus', { approve, of: frames.length }), rest];
		})
		.register('guild.v1.DeliberateConfig', () => () => [frame('guild.v1.Deliberation', { text: 'the dissenters explained' })])
		.register('guild.v1.ChallengeConfig', () => () => [frame('guild.v1.ChallengeAnswers', { text: 'one dismissed concern named' })]);
	return registry;
}
/** Checks a flow against the registry's manifests and runs it with the registry's components. */
const play = (flow: string, registry: SemanticExtensionRegistry, given: Frame[] = [], retries = 0) => drive(check(registry.catalog, flow), registry.typed, given, { retries });
// A condition's frame: the name is the condition, and the value names its own type.
const question: Frame[] = [{ name: 'question-given', value: typedStruct('example.v1.Question', { text: 'Should the kernel hand out one due step or a batch?' }) }];
const sorted = (names: string[]) => [...names].sort();

test('the issue digest establishes digest-written', async () => {
	expect((await play(digest, standIns())).established).toEqual(['digest-written']);
});

test('a query that fails once and is retried leaves the same board', async () => {
	expect((await play(digest, standIns({}, 1), [], 1)).construct).toEqual((await play(digest, standIns())).construct);
});

test('with both queries skipped the digest is not written', async () => {
	const result = await play(digest, standIns({}, 2));
	expect(result.notEstablished).toEqual(['digest-written']);
	const busy = { attempt: 1, reason: 'failed', message: 'archive busy' } as const;
	expect(result.skipped).toEqual([{ id: 'open-issues', ...busy }, { id: 'stale-issues', ...busy }]);
	expect(result.passedOver).toEqual(['digest']);
	expect(flat(result.construct).map((f) => f.author)).not.toContain('digest');
});

test('the review panel when the reviewers disagree', async () => {
	const result = await play(review, standIns({ dijkstra: 'approve', vector: 'reject', lamport: 'approve' }), question);
	expect(sorted(result.established)).toEqual(['guild.v1.Consensus', 'guild.v1.Deliberation', 'lotfi-assessed', 'validation-criteria']);
	expect(sorted(result.notEstablished)).toEqual(['guild.v1.Blocking', 'guild.v1.ChallengeAnswers']);
});

test('the review panel when every reviewer approves', async () => {
	const result = await play(review, standIns({ dijkstra: 'approve', vector: 'approve', lamport: 'approve' }), question);
	expect(sorted(result.established)).toEqual(['guild.v1.ChallengeAnswers', 'guild.v1.Consensus', 'validation-criteria']);
	expect(sorted(result.notEstablished)).toEqual(['guild.v1.Blocking', 'guild.v1.Deliberation', 'lotfi-assessed']);
});

test('a flow used as a step hands back what it provides under the step\'s name', async () => {
	const result = await play(document('example.v1.Weekly'), standIns());
	expect(result.established).toEqual(['digest-written']);
	expect(new Set(flat(result.construct).map((f) => f.author))).toEqual(new Set(['weekly']));
});

test('start refuses a missing and an unexpected frame', () => {
	const refusal = (given: Frame[]) => {
		try {
			new Run(check(standIns().catalog, review), given);
		} catch (e) {
			return e as Refused;
		}
	};
	expect(refusal([])).toMatchObject({ code: 'missing-input', names: ['question-given'] });
	expect(refusal([...question, { name: 'guild.v1.Dispute' }])?.code).toBe('unexpected-input');
});

test('complete, retry and skip are refused and change nothing', () => {
	const refused = (call: () => void) => {
		try {
			call();
		} catch (e) {
			return (e as Refused).code;
		}
	};
	const run = new Run(check(standIns().catalog, digest));
	const survey = run.next()!;
	const wrote = [frame('recon.v1.SurveyDocument', { archive: 'a' })];
	expect(refused(() => run.complete({ ...survey, attempt: 2 }, wrote))).toBe('wrong-attempt');
	expect(refused(() => run.complete(survey, [frame('recon.v1.QueryRows', { rows: [] })]))).toBe('not-provided');
	expect(refused(() => run.complete(survey, []))).toBe('nothing-added');
	run.retry(survey);
	expect(refused(() => run.complete(survey, wrote))).toBe('not-handed-out');
	const again = run.next()!;
	expect([again.id, again.attempt]).toEqual([survey.id, 2]);
	expect(refused(() => run.skip(survey, 'failed'))).toBe('wrong-attempt');
	expect(refused(() => run.skip(again, 'fialed' as 'failed'))).toBe('unknown-reason');
	run.complete(again, wrote);
	expect(refused(() => run.retry(again))).toBe('not-handed-out');
});

test('a config nothing is registered for fails before anything runs', async () => {
	await expect(drive(check(standIns().catalog, digest), new TypedExtensionRegistry())).rejects.toThrow('nothing is registered');
});

test('a flow that does not pass throws its problems', () => {
	expect(() => check(standIns().catalog, digest.replace('digest-written', 'digest-writen'))).toThrow(CheckFailed);
});

test('whoever composes a flow finds a component by its description', () => {
	const found = (description: string) => standIns().find(description).map((m) => (m.metadata as { name: string }).name);
	expect(found('')).toEqual(['recon.v1.Recon', 'matrix.v1.model-step', 'guild.v1.Guild', 'matrix.v1.AgentStep', 'gnx.v1.IssueDigest']);
	expect(found('COUNTS every verdict')).toEqual(['guild.v1.Guild']); // a command's description, in any case
	expect(found('one model call')).toEqual(['matrix.v1.model-step']); // the component's own description
	expect(found('counts invoices')).toEqual([]);
});

// Two drafts made side by side and brought together. A mock: these agents do not exist.
const drafts = (integrator?: string) => {
	const agent = (name: string) => ({ '@type': 'matrix.v1.AgentStepConfig', agent: name });
	const step = (name: string, requires: string[], provides: string[], typedConfig: object) => ({ config: { name, typedConfig }, requires, provides });
	const branches = ['a', 'b'].map((x) => ({ steps: [step(`draft-${x}`, ['asked'], ['drafted'], agent(x))] }));
	const steps = [
		{ config: { name: 'drafts', typedConfig: { '@type': 'slick.v1alpha1.Parallel', branches } } },
		step('pick', ['drafted'], ['chosen'], { '@type': 'slick.v1alpha1.Integrate', ...(integrator && { with: agent(integrator) }) })
	];
	const spec = { requires: ['asked'], provides: ['chosen'], conditions: ['asked', 'drafted', 'chosen'].map((name) => ({ name })), steps };
	return check(standIns().catalog, JSON.stringify({ apiVersion: 'slick/v1alpha1', kind: 'Flow', metadata: { name: 'mock.v1.Drafts' }, spec }));
};
const by = (frames: Frame[], name: string) => frames.filter((f) => f.name === name).map((f) => configOf(f.value!).fields.by);
const answer = (who: unknown): Frame => ({ name: 'matrix.v1.AgentResponse', value: typedStruct('matrix.v1.AgentResponse', { by: who }) });

test('two branches are brought together by the last, or by an integrator that is shown each', async () => {
	const shown: string[][] = [];
	const typed = new TypedExtensionRegistry().register('matrix.v1.AgentStepConfig', (c) => (_, construct) => {
		if (construct) shown.push(...construct.parts!.map((p) => flat(p.construct!).map((f) => f.author!)));
		return [answer(c.agent)];
	});
	const last = await drive(drafts(), typed, [{ name: 'asked' }]);
	expect([by(flat(last.construct), 'chosen'), shown]).toEqual([['a', 'b'], []]); // what each branch made last
	const judged = await drive(drafts('judge'), typed, [{ name: 'asked' }]);
	expect([by(flat(judged.construct), 'chosen'), shown]).toEqual([['judge'], [['draft-a'], ['draft-b']]]);
});

test('a judge that hands back a draft has chosen it: picked in both rounds, it is one draft', async () => {
	const step = (name: string, requires: string[], provides: string[], config: object = {}) => ({ config: { name, typedConfig: { '@type': 'matrix.v1.AgentStepConfig', agent: name, ...config } }, requires, provides });
	const judge = step('judge', ['draft'], ['best'], { '@type': 'slick.v1alpha1.Integrate', agent: undefined, with: { '@type': 'matrix.v1.AgentStepConfig', agent: 'judge' } });
	const rounds = { config: { name: 'rounds', typedConfig: { '@type': 'slick.v1alpha1.Loop', rounds: 2, steps: [step('write', ['asked'], ['draft']), judge] } } };
	const spec = { requires: ['asked'], provides: ['read'], conditions: ['asked', 'draft', 'best', 'read'].map((name) => ({ name })), steps: [rounds, step('reader', ['best'], ['read'])] };
	const flow = check(standIns().catalog, JSON.stringify({ apiVersion: 'slick/v1alpha1', kind: 'Flow', metadata: { name: 'mock.v1.BestOfTwo' }, spec }));
	// The judge always picks the first draft. The others say how much they were handed.
	const typed = new TypedExtensionRegistry().register('matrix.v1.AgentStepConfig', () => (frames, construct) => (construct ? [frames[0]] : [answer(frames.length)]));
	expect(by(flat((await drive(flow, typed, [{ name: 'asked' }])).construct), 'read')).toEqual([1]);
	const channel = new Channel({ flow });
	channel.post('user', 'asked');
	expect(await driveChannel(channel, typed, { most: 2 })).toBe(1);
	expect(by(channel.entries, 'read')).toEqual([1]);
});

test('a step can end by choosing among what it was handed', () => {
	const run = new Run(drafts('judge'), [{ name: 'asked' }]);
	for (const step of [run.next()!, run.next()!]) run.complete(step, [answer(step.step.config.name)]);
	const pick = run.next()!;
	expect(() => run.choose(pick, [7])).toThrow('not-handed:');
	expect(() => run.choose(pick, [NaN])).toThrow('not places');
	run.choose(pick, [0]);
	expect(by(flat(run.result().construct), 'chosen')).toEqual(['draft-a']);
});

// Flows live on one channel. A mock: these components do not exist. Each flow is one step that uses the command of its name.
function open(...flows: [name: string, requires: string[], provides: string[]][]) {
	const { catalog } = standIns();
	const typed = new TypedExtensionRegistry();
	const live: Record<string, Checked> = {};
	for (const [name, requires, provides] of flows) {
		const config = `mock.v1.${name}`;
		const head = (kind: string, n: string) => ({ apiVersion: 'slick/v1alpha1', kind, metadata: { name: n } });
		catalog.add(JSON.stringify({ ...head('Capability', config), spec: { commands: [{ name: 'run', config, requires, provides }] } }));
		const steps = [{ config: { name, typedConfig: { '@type': config } } }];
		live[name] = check(catalog, JSON.stringify({ ...head('Flow', `${config}Flow`), spec: { requires, provides, steps } }));
		typed.register(config, () => () => provides.map((n) => ({ name: n })));
	}
	return { channel: new Channel(live), typed };
}

test('an approval releases the draft it is about and no other', async () => {
	const { channel, typed } = open(['ship', ['ticket', 'draft', 'approval'], ['sent']]);
	const ticket = channel.post('user', 'ticket');
	const one = channel.post('alice', 'draft', undefined, [ticket]);
	channel.post('carol', 'draft', undefined, [ticket]);
	expect(channel.waiting).toEqual([]);
	const approval = channel.post('bob', 'approval', typedStruct('mock.v1.Approval', { by: 'bob' }), [one]);
	expect(await driveChannel(channel, typed, { most: 10 })).toBe(1);
	expect(channel.entries.at(-1)).toMatchObject({ author: 'ship', name: 'sent', about: [ticket, one, approval] });
	expect(channel.entries[0]).toEqual({ sequence: 0, author: 'user', name: 'ticket', about: [] });
	expect(channel.endings.map((e) => [e.work.flow, e.id, 'wrote' in e])).toEqual([['ship', 'ship', true]]);
});

test('flows pick up what others made, and going round is told', async () => {
	const { channel, typed } = open(['writer', ['draft', 'review'], ['draft']], ['reviewer', ['draft'], ['review']]);
	expect(channel.circular).toEqual(['writer', 'reviewer']);
	channel.post('ann', 'draft');
	expect(await driveChannel(channel, typed, { most: 5 })).toBe(5);
	expect(channel.entries.map((e) => e.author)).toEqual(['ann', 'reviewer', 'writer', 'reviewer', 'writer', 'reviewer']);
});

test('the calls of a channel and what they refuse', () => {
	const { channel } = open(['writer', ['ticket'], ['draft']]);
	expect(() => channel.post('writer', 'ticket')).toThrow('author-is-a-flow');
	expect(() => channel.post('user', 'ticket', undefined, [3])).toThrow('no-such-entry');
	channel.post('user', 'ticket');
	const [work] = channel.waiting;
	channel.start(work);
	expect(() => channel.start(work)).toThrow('already-started');
	const step = channel.next(work)!;
	channel.retry(work, step);
	expect(() => channel.skip(work, step, 'stopped')).toThrow('not-handed-out');
	channel.skip(work, channel.next(work)!, 'stopped', 'by hand');
	expect(channel.entries.length).toBe(1);
	expect(channel.endings[0].skipped).toEqual({ id: 'writer', attempt: 2, reason: 'stopped', message: 'by hand' });
	expect(channel.next(work)).toBeUndefined(); // the run is over
	expect(() => open(['writer', [], ['draft']])).toThrow(CheckFailed);
});

test('an answer the step cannot take is a failed attempt', async () => {
	const { channel, typed } = open(['writer', ['ticket'], ['draft']]);
	const told: string[] = [];
	typed.register('mock.v1.writer', () => () => [{ name: 'nobody-asked' }]);
	channel.post('user', 'ticket');
	expect(await driveChannel(channel, typed, { most: 5, retries: 1, failed: (step, why) => told.push(`${step.attempt} ${(why as Refused).code}`) })).toBe(1);
	expect([told, channel.entries.length]).toEqual([['1 not-provided', '2 not-provided'], 1]);
	expect(channel.endings[0].skipped).toMatchObject({ attempt: 2, reason: 'failed', message: expect.stringContaining('not-provided') });
	// A component that returns nothing for a step that had to give something is the same.
	typed.register('mock.v1.writer', () => () => {});
	channel.post('user', 'ticket');
	await driveChannel(channel, typed, { most: 5 });
	expect('skipped' in channel.endings[1]).toBe(true);
});

test('work that waits at once runs together, up to the limit, and each result is about its own', async () => {
	const { channel, typed } = open(['writer', ['ticket'], ['draft']]);
	const events: string[] = [];
	typed.register('mock.v1.writer', () => async ([ticket]) => {
		const n = Number(configOf(ticket.value!).fields.n);
		events.push(`start ${n}`);
		await Bun.sleep(20 - 10 * n);
		events.push(`end ${n}`);
		return [{ name: 'draft', value: typedStruct('mock.v1.Draft', { of: n }) }];
	});
	for (const n of [0, 1, 2]) channel.post('user', 'ticket', typedStruct('mock.v1.Ticket', { n }));
	expect(await driveChannel(channel, typed, { most: 2 })).toBe(2);
	expect(events).toEqual(['start 0', 'start 1', 'end 1', 'end 0']);
	expect(channel.entries.slice(3).map((e) => [configOf(e.value!).fields.of, e.about])).toEqual([[1, [1]], [0, [0]]]);
	expect(channel.waiting).toEqual([{ flow: 'writer', given: [2] }]);
});
