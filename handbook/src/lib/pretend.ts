import { COMMANDS } from './parts';
import type { Mark } from './play';
import { bodies, LOOP, nameOf, PARALLEL, type Step, typeOf } from './write';

/** Rules slick does not have, so that a figure can show what would come of them. slick plays no part here. */
export type Rule = 'replace' | 'early' | 'half' | 'erase' | 'peek';
export function pretend(steps: Step[], rule: Rule): Record<string, Mark> {
	const marks: Record<string, Mark> = {}, board = new Set<string>();
	function go(list: Step[], until?: string) {
		for (const s of list) {
			if (until && board.has(until)) return;
			const type = typeOf(s), config = s.config.typedConfig, part = COMMANDS[type], own = part?.requires ?? [], stated = s.requires ?? [];
			// The branch that was written last is the quick one.
			if (type === PARALLEL) { for (const b of bodies(s).slice(1).reverse()) go(b); continue; }
			if (type === LOOP) { for (let i = 0; i < config.rounds; i++) go(bodies(s)[0], rule === 'early' ? 'draft' : undefined); continue; }
			const asks = rule === 'replace' && stated.length ? stated : [...own, ...stated], name = nameOf(s);
			if (!asks.every((n) => board.has(n))) { marks[name] = 'over'; continue; }
			const failed = config.fail || !own.every((n) => board.has(n));
			marks[name] = failed ? 'bad' : 'ok';
			if (!failed || rule === 'half') for (const n of [...part.provides, ...(s.provides ?? [])]) board.add(n);
			if (rule === 'erase' && config.erases) board.delete(config.erases);
		}
	}
	go(steps);
	return marks;
}
