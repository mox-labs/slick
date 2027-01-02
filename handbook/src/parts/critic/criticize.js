import { data, says } from '../../lib/say';

export default ({ happyWith }) => ([draft]) => {
  const seen = data('mock.v1.Seen', says(draft));
  const number = parseInt(says(draft).split(' ')[1]);
  return number >= happyWith ? [seen] : [seen, data('mock.v1.Comment', `about draft ${number}: not yet`)];
};
