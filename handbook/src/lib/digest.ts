import { flow, MODEL, QUERY, type Step, step, SURVEY } from './write';

/** Monday's digest: the flow of the story, its steps, and the made-up issues it reads. */
export const OPEN = 'open-issues-selected', STALE = 'stale-issues-selected', DONE = 'digest-written', TEXT = 'matrix.v1.model-call', ROWS = 'recon.v1.QueryRows';
export const WHAT: Record<string, string> = { survey: 'snapshots the issues', 'open-issues': 'picks the open ones', 'stale-issues': 'picks the forgotten ones', digest: 'writes five lines' };
export type Name = 'survey' | 'open-issues' | 'stale-issues' | 'digest';
export const NAMES: Name[] = ['survey', 'open-issues', 'stale-issues', 'digest'];
export const QUERIES: Name[] = ['open-issues', 'stale-issues'];

/** The steps. With `facts` the queries state what their rows are, and the digest waits for both. `fails` are the steps that fail. */
export function steps(facts: boolean, fails: readonly string[] = []): Record<Name, Step> {
	const no = (n: string) => (fails.includes(n) ? { fail: true } : {});
	return {
		survey: step('survey', SURVEY, no('survey')),
		'open-issues': step('open-issues', QUERY, { where: 'open', ...no('open-issues') }, [], facts ? [OPEN] : []),
		'stale-issues': step('stale-issues', QUERY, { where: 'forgotten', ...no('stale-issues') }, [], facts ? [STALE] : []),
		digest: step('digest', MODEL, { prompt: 'five lines', ...no('digest') }, facts ? [OPEN, STALE] : [ROWS], facts ? [DONE] : [])
	};
}
export const digest = (order: Name[], facts: boolean, fails: readonly string[] = []) => flow('gnx.v1.IssueDigest', [facts ? DONE : TEXT], order.map((n) => steps(facts, fails)[n]));

/** Number, title, state, days since anyone touched it. */
export const ISSUES: [number, string, string, number][] = [
	[101, 'Flow with a trailing comma is accepted', 'open', 3], [102, 'Write down the step id format', 'open', 200], [103, 'Registry: Python binding', 'open', 40],
	[104, 'Loop of zero rounds crashes', 'closed', 10], [105, 'Rename a comment in the protos', 'open', 120], [106, 'Typo in README', 'closed', 300]
];
/** The five lines, from the sets of rows the digest was handed and nothing else. */
export function five(by: string[]): string[] {
	const open = by.includes('open-issues'), stale = by.includes('stale-issues');
	if (open && stale) return ['Four issues are open: #101, #102, #103 and #105.', '#101: a flow with a trailing comma is accepted.', '#103: the registry has no Python binding.', 'Two are forgotten: #102 and #105, untouched for over 90 days.', '#102 has waited longest, 200 days.'];
	if (open) return ['Four issues are open: #101, #102, #103 and #105.', '#101: a flow with a trailing comma is accepted.', '#102: write down the step id format.', '#103: the registry has no Python binding.', '#105: rename a comment in the protos.'];
	return ['Two issues have been untouched for over 90 days.', '#102: write down the step id format.', 'Nobody has touched it for 200 days.', '#105: rename a comment in the protos.', 'Nobody has touched it for 120 days.'];
}
