import { data } from '../../lib/say';

export default () => (frames, construct) => [data('mock.v1.Merged', `${construct.parts.length} put together`)];
