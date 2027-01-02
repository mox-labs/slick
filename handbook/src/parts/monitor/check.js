import { data, says } from '../../lib/say';

export default ({ allow }) => ([report]) => {
  const failed = parseInt(says(report));
  const seen = data('mock.v1.Seen', `${failed} failed, ${allow} allowed`);
  return failed <= allow ? [seen, data('mock.v1.TestsPass', 'holds')] : [seen];
};
