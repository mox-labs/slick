/**
 * Runs the three programs of "slick in code", and every TypeScript program the page printed while
 * `tools/walk.js` went through it in a browser (they arrive here on port 6331). `bun tools/check.ts [folder of printed programs]`
 */
import { $ } from 'bun';
import { mkdirSync, readdirSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';

const here = resolve(import.meta.dir, '..'), slick = resolve(here, '..'), code = `${here}/src/code`;
const WANT = 'draft ann Tea, described at some length.\ndraft ben Tea, described briefly.\nbest choose Tea, described briefly.\nachieved best\n';
const same = (lang: string, got: string) => console.log(lang, got === WANT ? 'prints what it should' : `DIFFERS:\n${got}`);

same('TypeScript', await $`bun host.ts`.cwd(code).text());
same('Python', await $`${slick}/crusts/python/.venv/bin/python host.py`.cwd(code).text());
const crate = process.env.CRATE ?? `${process.env.TMPDIR}/slick-handbook-host`;
mkdirSync(`${crate}/src`, { recursive: true });
writeFileSync(`${crate}/Cargo.toml`, `[package]\nname = "host"\nversion = "0.0.0"\nedition = "2021"\n[dependencies]\nslickit = { path = "${slick}" }\nserde_json = "1"\n[workspace]\n`);
await Bun.write(`${crate}/src/main.rs`, Bun.file(`${code}/host.rs`));
await $`cargo build --offline -q`.cwd(crate);
same('Rust', await $`${crate}/target/debug/host`.cwd(code).text());

const folder = process.argv[2];
if (folder) {
	const files = readdirSync(folder).filter((f) => f.endsWith('.ts')), bad: string[] = [];
	for (let i = 0; i < files.length; i += 8)
		await Promise.all(files.slice(i, i + 8).map(async (f) => {
			const r = await $`bun run --tsconfig-override=${here}/tsconfig.json ${folder}/${f}`.cwd(here).nothrow().quiet();
			if (r.exitCode || !r.stdout.includes('achieved')) bad.push(`${f}: ${r.stderr.toString().slice(0, 300)}`);
		}));
	console.log(`${files.length} printed programs run, ${bad.length} failed`, ...bad);
}
