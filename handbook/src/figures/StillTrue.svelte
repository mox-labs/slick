<!-- A pass that was about an older draft, and what to do about it. -->
<script lang="ts">
	import { flow, loop, MODEL, SEND, step } from '../lib/write';
	import Bench from '../ui/Bench.svelte';
	import Pick from '../ui/Pick.svelte';
	type Way = 'same' | 'own' | 'again' | 'loop' | 'apart';
	let way = $state<Way>('same');
	const write = (prompt: string) => step('write', MODEL, { prompt }, [], ['draft']), fix = (to: string) => step('fix', MODEL, { prompt: 'draft two' }, ['draft'], [to]), ship = (...needs: string[]) => step('ship', SEND, {}, needs, ['shipped']);
	const test = (name: string, of: string, gives: string, more = {}) => step(name, 'mock.v1.TryTestsConfig', more, [of], [gives]);
	const STEPS = {
		same: [write('draft one'), test('test', 'draft', 'tests-pass'), fix('draft'), ship('draft', 'tests-pass')],
		own: [write('draft one'), test('test', 'draft', 'tests-pass'), fix('fixed-draft'), ship('fixed-draft', 'fixed-tests-pass')],
		again: [write('draft one'), test('test', 'draft', 'tests-pass'), fix('fixed-draft'), test('test-again', 'fixed-draft', 'fixed-tests-pass'), ship('fixed-draft', 'fixed-tests-pass')],
		loop: [loop('twice', 2, write('a draft'), test('test', 'draft', 'tests-pass', { failsAt: 2 }), ship('draft', 'tests-pass'))],
		apart: [loop('twice', 2, step('round', 'mock.v1.RoundConfig'))]
	};
	const END: Record<Way, string> = {
		same: '<b>Shipped, and nobody tested draft two.</b> <b class="n">ship</b> was handed both drafts, and a pass that was about the first.', own: '',
		again: '<b>Shipped.</b> What went out was tested.', loop: '<b>Shipped twice.</b> In round 2 the test failed, and <b class="n">ship</b> went ahead on the pass from round 1.',
		apart: '<b>Shipped once.</b> In round 2 the test failed, and <b class="n">ship</b> was passed over. It had no older pass to go on.'
	};
	const f = $derived(flow('example.v1.Release', ['shipped'], STEPS[way]));
</script>

<Bench flow={f} fromStart line={(m) => (m.how === 'end' ? [END[way], way === 'again' || way === 'apart' ? 'good' : 'bad'] : undefined)}>
	{#snippet controls()}<Pick bind:value={way} options={[['same', 'Mended after the test'], ['own', 'The mended draft has its own name'], ['again', 'And it is tested again'], ['loop', 'In a Loop, and test 2 fails'], ['apart', 'The round is a flow of its own']]} />{/snippet}
</Bench>
