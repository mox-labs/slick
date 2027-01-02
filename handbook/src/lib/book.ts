export type Chapter = { id: string; title: string; line: string };
export type Part = { id: string; title: string; line: string; chapters: Chapter[] };
const c = (id: string, title: string, line: string): Chapter => ({ id, title, line });

/** The book, in the order it is read. Each id is a file in `chapters` and an address. */
export const BOOK: Part[] = [
	{ id: 'story', title: 'One small job', line: 'Why slick exists, told with five lines every Monday.', chapters: [
		c('five-lines', 'Five lines every Monday', 'One script for each request, and what that costs.'),
		c('the-gap', 'A gap, and one shared edge', 'What makes two parts fit that have never met.'),
		c('arranged', 'Good parts, badly arranged', 'The order of a flow, checked before it runs.'),
		c('the-board', 'Nobody hands anything to anybody', 'Steps leave things on a record, and pick things up from it.'),
		c('which-rows', 'Rows, but which rows?', 'Why knowing the type is not enough.'),
		c('three-drafts', 'Three drafts', 'Trying more than once, and choosing.'),
		c('fold', 'Fold it up', 'A flow becomes a part of another.'),
		c('which-one', 'Yes, but to which one?', 'Several people, several requests, one answer that must find its place.'),
		c('next-monday', 'Next Monday', 'The same requests again, this time from parts.')
	] },
	{ id: 'pieces', title: 'The pieces', line: 'Each part of slick by itself, and then together.', chapters: [
		c('component', 'Component', 'Anything that is handed something and gives something back.'),
		c('manifest', 'Manifest and config', 'What a part says about itself, and what you say to it.'),
		c('construct', 'The Construct', 'The record of a run.'),
		c('in-order', 'One after another', 'The plainest flow there is.'),
		c('parallel', 'Parallel', 'Side by side, without looking.'),
		c('loop', 'Loop', 'The same steps again.'),
		c('integrate', 'Integrate', 'Bringing many results back to one.'),
		c('flow-as-step', 'A flow as a step', 'Composition of compositions.'),
		c('combining', 'Putting them together', 'The same pieces, different ways of working.'),
		c('finding', 'Finding a part, and building it', 'Two registries.')
	] },
	{ id: 'conditions', title: 'Conditions', line: 'The idea everything else rests on.', chapters: [
		c('what-a-condition-is', 'What a condition is', 'What a thing is, and what it means here.'),
		c('before-and-after', 'Before and after', 'Preconditions, outcomes, and the order hidden in them.'),
		c('no-holes', 'No holes', 'How slick reads a flow before it runs.'),
		c('who-says-so', 'Who says it holds', 'Finishing is not the same as succeeding.'),
		c('still-true', 'Done, and still true', 'Conditions that outlive what they were about.'),
		c('the-promise', 'What a pass promises', 'And what it leaves open.'),
		c('where-from', 'Where the idea comes from', 'Gateways, planners, rooms full of notes.')
	] },
	{ id: 'coordination', title: 'Working together', line: 'When the work outlasts one run, and not everybody answers.', chapters: [
		c('beyond-one-run', 'Beyond one run', 'From composition to coordination.'),
		c('channel', 'The channel', 'Where flows and people leave things for each other.'),
		c('about', 'What belongs together', 'How an approval finds its draft.'),
		c('watching', 'Something that watches', 'Monitors, and work that starts by itself.'),
		c('no-answer', 'When nobody answers', 'Timeouts, and the three ways to give up on a step.'),
		c('circles', 'Going round in circles', 'Flows that feed each other.'),
		c('people', 'People and agents', 'Taking part, each at their own pace.'),
		c('who-does-what', 'Who does what', 'slick, the program that runs it, and more than one machine.'),
		c('monday-again', 'Monday, all of it', 'Composing and coordinating, in one figure.')
	] },
	{ id: 'reasons', title: 'Why it is this way', line: 'Each rule keeps something from going wrong, and each has its price.', chapters: [
		c('break-a-rule', 'Break a rule', 'Five rules that sound just as good, and what would come of them.'),
		c('why', 'The choices, and their price', 'What slick could have done instead, all in one place.'),
		c('a-language', 'Is slick a language?', 'Yes, a small one inside a toolkit.')
	] },
	{ id: 'reference', title: 'To look things up', line: 'The rules, the code, a place to write, and every word.', chapters: [
		c('refusals', 'What the check refuses', 'Every mistake it finds, and how to mend it.'),
		c('write-one', 'Write one', 'A whole flow to change, with slick reading along.'),
		c('in-code', 'slick in code', 'Python, TypeScript and Rust, and a program that runs a flow.'),
		c('one-page', 'All of it on one page', 'How the pieces hang together, and each in a line.'),
		c('glossary', 'Glossary', 'Every word the book uses in its own way.'),
		c('settled', 'What is settled, and what isn’t', 'An honest list.')
	] }
];
export const CHAPTERS = BOOK.flatMap((p) => p.chapters.map((ch) => ({ ...ch, part: p })));
