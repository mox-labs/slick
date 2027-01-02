import { data, says } from '../../lib/say';

export default ({ failsAt }) => {
  let tried = 0;
  return (drafts) => {
    if (++tried === failsAt) throw new Error('a test failed');
    return [data('mock.v1.TestReport', `tried ${says(drafts.at(-1))}`)];
  };
};
