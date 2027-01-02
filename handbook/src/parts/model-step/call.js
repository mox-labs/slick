import { data } from '../../lib/say';

export default ({ prompt, fail }) => (frames) => {
  if (fail) throw new Error('no answer');
  return [data('matrix.v1.model-call', frames.length ? `${prompt}, having read ${frames.length}` : prompt)];
};
