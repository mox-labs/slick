import { data } from '../../lib/say';

export default ({ person }) => () => {
  const answer = data('mock.v1.Answer', person);
  return person === 'yes' ? [answer, data('mock.v1.Approval', 'yes')] : [answer];
};
