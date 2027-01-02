import type { Typed } from 'slickit';

/** Writing flows. What these make is the document slick reads, and nothing else. */
export type Step = { config: { name: string; typedConfig: Typed & Record<string, any> }; requires?: string[]; provides?: string[] };
export type Flow = { apiVersion: string; kind: 'Flow'; metadata: { name: string }; spec: { config?: string; requires?: string[]; provides: string[]; conditions: { name: string }[]; steps: Step[] } };

const X = 'slick.v1alpha1.';
export const PARALLEL = X + 'Parallel', LOOP = X + 'Loop', INTEGRATE = X + 'Integrate', LAST = X + 'Last', ALL = X + 'All';
export const SURVEY = 'recon.v1.SurveyConfig', QUERY = 'recon.v1.QueryConfig', MODEL = 'matrix.v1.ModelStepConfig', SEND = 'mock.v1.SendConfig';
export const ROWS = 'recon.v1.QueryRows';

export const step = (name: string, type: string, fields: object = {}, requires: string[] = [], provides: string[] = []): Step =>
	({ config: { name, typedConfig: { '@type': type, ...fields } }, ...(requires.length && { requires }), ...(provides.length && { provides }) }) as Step;
export const parallel = (name: string, ...branches: Step[][]) => step(name, PARALLEL, { branches: branches.map((steps) => ({ steps })) });
export const loop = (name: string, rounds: number, ...steps: Step[]) => step(name, LOOP, { rounds, steps });
/** `how` is the integrator: slick's `LAST` or `ALL`, or the config type of any component. */
export const integrate = (name: string, how: string, from: string, to: string) => step(name, INTEGRATE, { with: { '@type': how } }, [from], [to]);

export const typeOf = (s: Step): string => s.config.typedConfig['@type']!;
export const nameOf = (s: Step) => s.config.name;
export const bodies = (s: Step): Step[][] => [s.config.typedConfig.steps ?? [], ...(s.config.typedConfig.branches ?? []).map((b: any) => b.steps ?? [])];
/** Every step, at any depth, but not inside a flow used as a step. */
export const walk = (steps: Step[]): Step[] => steps.flatMap((s) => [s, ...bodies(s).flatMap(walk)]);

/** A flow. Its conditions are all those its steps and its own edge mention. `config` is the type by which another flow uses it. */
export const flow = (name: string, provides: string[], steps: Step[], { requires = [], config }: { requires?: string[]; config?: string } = {}): Flow => ({
	apiVersion: 'slick/v1alpha1', kind: 'Flow', metadata: { name },
	spec: {
		...(config && { config }), ...(requires.length && { requires }), provides,
		conditions: [...new Set([...requires, ...walk(steps).flatMap((s) => s.provides ?? [])])].filter((n) => !n.includes('.')).map((name) => ({ name })),
		steps
	}
});
