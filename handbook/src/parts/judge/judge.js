import { data, says } from '../../lib/say';

export default () => (frames, construct) => {
  const shortest = frames.reduce((a, b) => (says(b).length < says(a).length ? b : a));
  return [data('mock.v1.Verdict', says(shortest))];
};
