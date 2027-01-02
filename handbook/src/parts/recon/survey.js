import { data } from '../../lib/say';

export default ({ fail }) => () => {
  if (fail) throw new Error('no answer');
  return [data('recon.v1.SurveyDocument', 'six issues')];
};
