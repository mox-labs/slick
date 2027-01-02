import { type Frame, typedStruct } from 'slickit';

/** A piece of data that says one thing, and what such a piece says. Every stand-in part speaks this way. */
export const data = (name: string, says: string): Frame => ({ name, value: typedStruct(name, { says }) });
export const says = (frame?: Frame): string => String((frame?.value as any)?.value?.says ?? '');
