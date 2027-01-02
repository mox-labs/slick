// End to end: the real slick binary through lib.ts.
//
// `slick.test.ts` stubs `$.process.run`, and the engine's test runner gives a
// test no process or file system of its own, so the real binary cannot be run
// there. This file is run by bun directly, and imports only lib.ts (which holds
// no `$`), so a drift between the CLI's flags or JSON and the mod's argv or
// reading of it fails here:
//
//   cargo build --features cli --bin slick && bun test ./plugin/mod/tests/slick-e2e.spec.ts      (from the repository root)
//
// `claude plugin test` does not pick it up (it runs `*.test.ts`). With no
// binary the binary's tests are skipped and say why.

import { existsSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { expect, test } from 'bun:test'

import {
  NO_SLICK_REMEDY,
  SLICK_GIT_TAG,
  SLICK_GIT_TAG_PUBLISHED,
  SLICK_MIN_VERSION,
  countsOf,
  outcomeOf,
  slickArgs,
  slickArgv,
} from '../lib.ts'
import type { SlickInput, SlickTool, ToolOutcome } from '../lib.ts'

const ROOT = resolve(import.meta.dir, '../../..')
const BIN = ROOT + '/target/debug/slick'
const FLOW = ROOT + '/examples/issue-digest/flow.json'
const CATALOG = ROOT + '/tests/manifests'
const present = existsSync(BIN)
if (!present) console.log(`SKIPPED: no slick binary at ${BIN}; build it with cargo build --features cli --bin slick`)

const run = (tool: SlickTool, input: SlickInput): ToolOutcome => {
  const ran = Bun.spawnSync(slickArgv(BIN, slickArgs(tool, input)))
  return outcomeOf(tool, 'path', { exitCode: ran.exitCode ?? -1, stdout: ran.stdout.toString(), stderr: ran.stderr.toString() })
}
type Report = { verdict: string; problems: { code: string; step: string }[]; matches: { role: string }[] }

test.skipIf(!present)('slick_check: the example flow passes', () => {
  const out = run('slick_check', { file: FLOW, catalog: CATALOG })
  expect([out.status, out.exitCode]).toEqual(['clean', 0])
  expect((out.report as Report).verdict).toBe('pass')
  expect(countsOf('slick_check', out.report)).toBe('0 problems')
})

test.skipIf(!present)('slick_check: a step that waits for what nothing provides is findings', () => {
  const flow = JSON.parse(readFileSync(FLOW, 'utf8'))
  flow.spec.steps.splice(1, 1)
  const file = join(mkdtempSync(join(tmpdir(), 'slick-e2e-')), 'flow=1.json')
  writeFileSync(file, JSON.stringify(flow))
  const out = run('slick_check', { file, catalog: CATALOG })
  expect([out.status, out.exitCode]).toEqual(['findings', 1])
  expect((out.report as Report).problems.map(p => [p.code, p.step])).toEqual([['not-fed', 'digest']])
})

test.skipIf(!present)('slick_validate: a manifest passes, and a document slick does not read is findings', () => {
  expect(run('slick_validate', { file: CATALOG + '/recon.v1.Recon.json' }).status).toBe('clean')
  expect(run('slick_validate', { file: ROOT + '/examples/issue-digest/mission.yaml' }).status).toBe('findings')
})

test.skipIf(!present)('slick_search: its flags reach the CLI', () => {
  const out = run('slick_search', { catalog: CATALOG, kind: 'recon.v1.QueryRows', role: 'provides' })
  expect(out.status).toBe('clean')
  expect((out.report as Report).matches.map(m => m.role)).toEqual(['provides'])
  expect(countsOf('slick_search', out.report)).toBe('1 matches, 0 problems')
})

test.skipIf(!present)('an unreadable input is could-not-run, not a pass; a path holding = reaches the CLI whole', () => {
  const missing = run('slick_validate', { file: ROOT + '/no-such-file.yaml' })
  expect([missing.status, missing.exitCode, missing.report]).toEqual(['could-not-run', 2, undefined])
  const odd = ROOT + '/no-such=catalog'
  const search = run('slick_search', { catalog: odd, kind: 'x.v1.y' })
  expect(search.status).toBe('could-not-run')
  expect(search.stderr).toContain(odd)
})

// Not skipped: the remedy for a missing slick must say what the session-start hook says.
test('the not-run remedy follows scripts/slick-hooks.py: MIN_VERSION, GIT_TAG, GIT_TAG_PUBLISHED', () => {
  const hooks = readFileSync(resolve(import.meta.dir, '../../scripts/slick-hooks.py'), 'utf8')
  const constant = (name: string): string | undefined => hooks.match(new RegExp(`^${name} = (.+?)(?:\\s+#.*)?$`, 'm'))?.[1]
  expect(constant('MIN_VERSION')).toBe(JSON.stringify(SLICK_MIN_VERSION))
  expect(constant('GIT_TAG')).toBe(JSON.stringify(SLICK_GIT_TAG))
  expect(constant('GIT_TAG_PUBLISHED')).toBe(SLICK_GIT_TAG_PUBLISHED ? 'True' : 'False')
  expect(NO_SLICK_REMEDY).toContain(SLICK_MIN_VERSION)
  expect(NO_SLICK_REMEDY.includes('not published yet')).toBe(!SLICK_GIT_TAG_PUBLISHED)
})
