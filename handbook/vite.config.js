import { svelte, vitePreprocess } from '@sveltejs/vite-plugin-svelte';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { defineConfig } from 'vite';

const sdk = resolve('../crusts/wasm');

/** The kernel as text inside the script, so that the page needs nothing beside it. */
const wasmText = {
	name: 'wasm-text',
	enforce: 'pre',
	load: (id) => (id.endsWith('.wasm?inline') ? `export default ${JSON.stringify(readFileSync(id.slice(0, -7), 'base64'))}` : undefined)
};

/** One file to open or to put on claude.ai: the script and the styles go inside the page. */
const oneFile = {
	name: 'one-file',
	enforce: 'post',
	generateBundle(_, bundle) {
		const page = bundle['index.html'];
		for (const [name, part] of Object.entries(bundle)) {
			if (part === page) continue;
			const text = part.type === 'chunk' ? part.code : String(part.source);
			if (part.type === 'chunk') page.source = page.source.replace(/<script type="module"[^>]*><\/script>/, '') + `<script type="module">${text.replaceAll('</script', '<\\/script')}</script>`;
			else page.source = page.source.replace(/<link rel="stylesheet" crossorigin[^>]*>/, () => `<style>${text}</style>`);
			delete bundle[name];
		}
	}
};

export default defineConfig({
	plugins: [wasmText, svelte({ configFile: false, preprocess: vitePreprocess() }), oneFile],
	resolve: {
		// The SDK is outside this folder and its protobuf runtime is installed here.
		dedupe: ['@bufbuild/protobuf'],
		alias: [
			{ find: 'slickit', replacement: `${sdk}/slickit.ts` },
			// The SDK loads its kernel from `pkg`, which is built for Node. Here it gets the one built for a page.
			{ find: './pkg/slickit_crust_wasm.js', replacement: resolve('kernel/slickit_crust_wasm.js') }
		]
	},
	server: { host: '127.0.0.1', fs: { allow: ['.', sdk] } },
	build: { assetsInlineLimit: 4_000_000, cssCodeSplit: false, modulePreload: false, chunkSizeWarningLimit: 4000 }
});
