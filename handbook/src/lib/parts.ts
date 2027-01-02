import './kernel';
import { type Component, type Manifest, TypedExtensionRegistry } from 'slickit';

/** The parts on the shelf. Each has a folder: its manifest, and one file for each command. All are stand-ins. */
const manifests = import.meta.glob<Manifest>('../parts/*/manifest.json', { eager: true, import: 'default' });
const builders = import.meta.glob<(config: any) => Component>('../parts/*/*.js', { eager: true, import: 'default' });
const sources = import.meta.glob<string>('../parts/*/*.js', { eager: true, query: '?raw', import: 'default' });

export type Command = { type: string; name: string; description: string; requires: string[]; provides: string[]; of: Manifest; source: string };

export const SHELF: Manifest[] = Object.values(manifests);
export const COMMANDS: Record<string, Command> = {};
export const typed = new TypedExtensionRegistry();
for (const [path, of] of Object.entries(manifests))
	for (const c of of.spec!.commands!) {
		const file = path.replace('manifest.json', `${c.name}.js`), type = c.config!;
		const source = sources[file].replace(/^import .*\n+/gm, '').replace(/^export default /m, '').trim().replace(/;$/, '');
		COMMANDS[type] = { type, name: c.name!, description: c.description!, requires: c.requires ?? [], provides: c.provides ?? [], of, source };
		typed.register(type, builders[file]);
	}
