import { data, says } from '../../lib/say';

export default () => ([comment]) => [data('mock.v1.Revision', `draft ${parseInt(says(comment).split(' ')[2]) + 1}`)];
