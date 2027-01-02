import './kernel';
import { Channel, type Due, type Entry, type Frame, typedStruct, type Work } from 'slickit';
import { check } from './play';
import { typed } from './parts';
import type { Flow } from './write';

/** Flows live on slick's own `Channel`. Work is done when a figure asks for it, so that it can be watched. */
export class Live {
	readonly channel: Channel;
	constructor(readonly flows: Record<string, Flow>) {
		this.channel = new Channel(Object.fromEntries(Object.entries(flows).map(([name, f]) => {
			const { flow, problems } = check(f);
			if (!flow) throw new Error(problems.map((p) => p.message).join('; '));
			return [name, flow];
		})));
	}
	get entries(): Entry[] { return this.channel.entries; }
	get waiting(): Work[] { return this.channel.waiting; }
	/** Someone who is not a flow puts something on the channel. Its place comes back. */
	post(author: string, name: string, says: string, about: number[] = []): number {
		return this.channel.post(author, name, typedStruct(`example.v1.${author}`, { says }), about);
	}
	/** One run, for one piece of work. `answer` gives what a step writes; without it the step's own part does. */
	run(work: Work, answer?: (due: Due) => Frame[]): void {
		this.channel.start(work);
		for (let due = this.channel.next(work); due; due = this.channel.next(work)) {
			try {
				this.channel.complete(work, due, answer?.(due) ?? ((typed.create(due.step.config.typedConfig)(due.frames, due.construct) ?? []) as Frame[]));
			} catch (e) {
				this.channel.skip(work, due, 'failed', e instanceof Error ? e.message : String(e));
			}
		}
	}
}
