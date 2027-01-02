import terms from './glossary.json';

export type Term = { term: string; says: string; chapter: string; also?: string[] };
export const GLOSSARY = [...(terms as Term[])].sort((a: Term, b: Term) => a.term.localeCompare(b.term));
const find = (t: string) => GLOSSARY.find((g) => g.term.toLowerCase() === t || g.also?.includes(t));

/** The term that is open, and the word it was asked at. */
export const open = $state<{ term?: Term; at?: HTMLElement }>({});
export function ask(term: string, at: HTMLElement) {
	const same = open.at === at;
	open.term = same ? undefined : (find(term) ?? { term, says: 'Not in the glossary yet.', chapter: '' });
	open.at = same ? undefined : at;
}
