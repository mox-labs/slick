import { flow, integrate, type Flow, MODEL, parallel, SEND, step } from './write';

/** The flows that other flows here use as a step, by the config type that picks them. */
export const INNER: Record<string, Flow> = {
	'mock.v1.DraftsConfig': flow('mock.v1.Drafts', ['best'], [
		parallel('writers', [step('ann', MODEL, { prompt: 'short' }, [], ['draft'])], [step('ben', MODEL, { prompt: 'a longer one' }, [], ['draft'])]),
		integrate('choose', 'mock.v1.JudgeConfig', 'draft', 'best')
	], { config: 'mock.v1.DraftsConfig' }),
	'mock.v1.RoundConfig': flow('mock.v1.Round', ['shipped'], [
		step('write', MODEL, { prompt: 'a draft' }, [], ['draft']),
		step('test', 'mock.v1.TryTestsConfig', { failsAt: 2 }, ['draft'], ['tests-pass']),
		step('ship', SEND, {}, ['draft', 'tests-pass'], ['shipped'])
	], { config: 'mock.v1.RoundConfig' })
};
