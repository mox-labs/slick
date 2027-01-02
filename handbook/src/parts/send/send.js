import { data } from '../../lib/say';

export default ({ fail }) => () => {
  if (fail) throw new Error('no answer');
  return [data('mock.v1.Receipt', 'sent')];
};
