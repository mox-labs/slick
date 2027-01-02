import { readFileSync } from 'node:fs';
import { Catalog, check, drive, flat, type Frame, TypedExtensionRegistry, typedStruct } from 'slickit';

const TEXT = 'mock.v1.Text';
const text = (says: string): Frame => ({ name: TEXT, value: typedStruct(TEXT, { says }) });
const says = (frame: Frame): string => (frame.value as any).value.says;

// One function for each config type. It takes the config and gives back the component.
const typed = new TypedExtensionRegistry()
  .register('mock.v1.WriterConfig', ({ style }) => async () => [text(`Tea, described ${style}.`)])
  .register('mock.v1.ShortestConfig', () => (drafts) => [text(drafts.map(says).sort((a, b) => a.length - b.length)[0])]);

const read = (file: string) => readFileSync(file, 'utf8');
const flow = check(new Catalog(read('writer.json'), read('judge.json')), read('flow.json'));
const result = await drive(flow, typed);

for (const frame of flat(result.construct)) if (!frame.name.includes('.')) console.log(frame.name, frame.author, says(frame));
console.log('achieved', result.established.join());
