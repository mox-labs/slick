import type { Manifest } from 'slickit';
import { INNER } from './inner';
import { COMMANDS, SHELF } from './parts';
import { type Flow, typeOf, walk } from './write';

/** JSON, with short lists and objects kept on one line. */
export const pretty = (v: unknown) =>
	JSON.stringify(v, null, 2).replace(/\{\n\s+"name": ("[^"]+")\n\s+\}/g, '{ "name": $1 }').replace(/\[\n\s+("[^"\n]*")\n\s+\]/g, '[$1]');

const typesOf = (f: Flow) => walk(f.spec.steps).flatMap((s) => [typeOf(s), s.config.typedConfig.with?.['@type']]).filter(Boolean) as string[];

/** A whole TypeScript program that runs the flow with the parts this page ran it with. */
export function program(f: Flow): string {
	const inner = Object.keys(INNER).filter((t) => typesOf(f).includes(t)).map((t) => INNER[t]);
	const types = [...new Set([f, ...inner].flatMap(typesOf))].filter((t) => COMMANDS[t]);
	const manifests: (Manifest | Flow)[] = [...SHELF.filter((m) => m.spec!.commands!.some((c) => types.includes(c.config!))), ...inner];
	return `import { Catalog, check, drive, flat, type Frame, TypedExtensionRegistry, typedStruct } from 'slickit';

const data = (name: string, says: string): Frame => ({ name, value: typedStruct(name, { says }) });
const says = (frame: Frame) => (frame.value as any)?.value?.says ?? '';

// What runs. One function for each config type; here they are stand-ins.
const typed = new TypedExtensionRegistry<any>()
${types.map((t) => `  .register('${t}', ${COMMANDS[t].source.replace(/\n/g, '\n  ')})`).join('\n')};

// What each component is, in its manifest.
const manifests = ${pretty(manifests)};

const flow = ${pretty(f)};

const checked = check(new Catalog(...manifests.map((m) => JSON.stringify(m))), JSON.stringify(flow));
const result = await drive(checked, typed, [], { failed: (due, why) => console.log(due.id, String(why)) });

for (const frame of flat(result.construct)) console.log(frame.name, '|', frame.author, '|', says(frame));
console.log('achieved', result.established, 'missing', result.notEstablished, 'given up', result.skipped);
`;
}
