import { initSync } from '../../kernel/slickit_crust_wasm.js';
import wasm from '../../kernel/slickit_crust_wasm_bg.wasm?inline';

// The Rust kernel. Import this before anything that uses `slickit`.
initSync({ module: Uint8Array.from(atob(wasm), (c) => c.charCodeAt(0)) });
