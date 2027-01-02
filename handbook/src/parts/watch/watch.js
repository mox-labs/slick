import { data, says } from '../../lib/say';

export default ({ limit }) => ([reading]) => {
  const took = parseInt(says(reading));
  const seen = data('mock.v1.Seen', `${took} s, ${limit} s allowed`);
  return took <= limit ? [seen] : [seen, data('mock.v1.TooSlow', `${took} seconds`)];
};
