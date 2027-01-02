import { data } from '../../lib/say';

export default ({ failing, strict }) => () => {
  if (strict && failing) throw new Error(`${failing} of 40 failed`);
  return [data('mock.v1.TestReport', `${failing} of 40 failed`)];
};
