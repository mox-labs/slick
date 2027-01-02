import { data, says } from '../../lib/say';

export default ({ atMost }) => ([draft]) => {
  const words = parseInt(says(draft));
  const seen = data('mock.v1.Seen', `${words} words`);
  return atMost && words > atMost ? [seen] : [seen, data('mock.v1.Approval', `yes to ${words} words`)];
};
