const FLAG = 'M1 0H3V1H11L9 4 11 7H3V12H1Z';
const SHAPE: Record<string, string> = { SurveyDocument: 'M6 0 12 6 6 12 0 6Z', QueryRows: 'M1 1H11V11H1Z', 'model-call': 'M6 0A6 6 0 1 1 5.99 0Z', Chart: 'M6 0 12 12H0Z', LoginToken: 'M3 0H9L12 6 9 12H3L0 6Z' };
/** A condition flies a flag. A type has a shape of its own. */
export const markOf = (name: string) => (name.includes('.') ? (SHAPE[name.split('.').pop()!] ?? SHAPE.Chart) : FLAG);
