import { data } from '../../lib/say';

export default ({ where, fail }) => () => {
  if (fail) throw new Error('no answer');
  return [data('recon.v1.QueryRows', where)];
};
