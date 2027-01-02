export const calm = typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches;
export const wait = (ms: number) => new Promise<void>((done) => setTimeout(done, calm ? Math.min(ms, 400) : ms));
export const move = (el: Element, frames: Keyframe[], o: KeyframeAnimationOptions = {}) =>
	calm ? undefined : el.animate(frames, { duration: 520, easing: 'cubic-bezier(.2,.8,.2,1)', fill: 'backwards', ...o });
