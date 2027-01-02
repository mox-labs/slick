import { CHAPTERS } from './book';

const KEY = 'slick-handbook-read';
const stored = (): string[] => { try { return JSON.parse(localStorage.getItem(KEY) ?? '[]'); } catch { return []; } };
const here = () => { const id = location.hash.slice(1); return CHAPTERS.some((c) => c.id === id) ? id : ''; };

/** Where the reader is, and what they have read to the end. An empty id is the cover. */
export const place = $state({ id: here(), read: stored() });
addEventListener('hashchange', () => {
	// An address that is not a chapter is a spot on this page, or nothing.
	if (location.hash && !here()) return;
	place.id = here();
	scrollTo(0, 0);
});
export function finish(id: string) {
	if (!id || place.read.includes(id)) return;
	place.read.push(id);
	try { localStorage.setItem(KEY, JSON.stringify(place.read)); } catch { /* Only a convenience. */ }
}
export function forget() {
	place.read = [];
	try { localStorage.removeItem(KEY); } catch { /* The same. */ }
}
