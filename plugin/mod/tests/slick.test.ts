// Tests for the slick mod. Every host call the mod makes is stubbed: the
// session's folder is /work, the file system is the sets below, and
// `$.process.run` records the argv it was handed and answers a canned exit.

import { expect, test } from 'claude-code/testing'

import { NO_SLICK_REMEDY, SLICK_GIT_TAG, SLICK_MIN_VERSION, TOOLS, slickArgv } from '../lib.ts'

type Run = { exitCode: number; stdout: string; stderr: string }
type Host = {
  /** The PATH value `$.env.get('PATH')` answers. */
  path?: string
  /** Files that stat as files, by absolute path. */
  files?: string[]
  /** Paths whose resolved location differs (a symbolic link): path -> realPath. */
  links?: Record<string, string>
  /** The text of the slick repository's Cargo.toml; absent, the read fails. */
  cargoToml?: string
  /** The answer to each `$.process.run`; absent, a clean empty report. */
  run?: (argv: readonly string[]) => Run | { deny: string }
  /** Whether `$.ui.open` places the pane. */
  isPlaced?: boolean
}
type Seen = { argv: readonly string[]; cwd?: string; timeoutMs?: number }[]

const DIRS = new Set(['/', '/work', '/work/components', '/work/src', '/work/templates', '/outside'])
const CLEAN: Run = { exitCode: 0, stdout: '{"verdict":"pass","problems":[]}', stderr: '' }
const SLICK_TOML = '[package]\nname = "slickit"\nversion = "0.4.0-alpha.1"\n\n[features]\ncli = []\n'

// Registers the stubs for one test and returns the argv log. Call it before
// the test's first call on `$`.
function host(on: (name: never, hook: never) => unknown, h: Host = {}): Seen {
  const seen: Seen = []
  const files = new Set(h.files ?? [])
  const reg = on as unknown as (name: string, hook: (...a: any[]) => unknown) => unknown
  reg('session.cwd', () => ({ value: '/work' }))
  reg('env.get', ($: unknown, e: { name: string }) => ({ value: e.name === 'PATH' ? h.path ?? '/usr/bin' : undefined }))
  reg('fs.stat', ($: unknown, e: { path: string; resolve: boolean }) => {
    const kind = files.has(e.path) ? 'file' : DIRS.has(e.path) ? 'dir' : undefined
    if (kind === undefined) return { deny: `ENOENT: ${e.path}` }
    const realPath = h.links?.[e.path] ?? e.path
    return { value: { kind, size: 0, mtimeMs: 0, isLink: realPath !== e.path, ...(e.resolve ? { realPath } : {}) } }
  })
  reg('fs.read', ($: unknown, e: { path: string }) =>
    e.path.endsWith('/Cargo.toml') && h.cargoToml !== undefined ? { value: h.cargoToml } : { deny: `ENOENT: ${e.path}` },
  )
  reg('process.run', ($: unknown, e: { argv: readonly string[]; init?: { cwd?: string; timeoutMs?: number } }) => {
    seen.push({ argv: e.argv, cwd: e.init?.cwd, timeoutMs: e.init?.timeoutMs })
    const answer = (h.run ?? (() => CLEAN))(e.argv)
    return 'deny' in answer ? answer : { value: answer }
  })
  reg('ui.open', () => ({ value: h.isPlaced === true ? { isPlaced: true } : { isPlaced: false, reason: 'no-surface: a -p run' } }))
  return seen
}

async function call($: any, tool: string, input: Record<string, unknown>): Promise<any> {
  const answer = await $.tool.call({ tool: 'mcp__slick__' + tool, ...input })
  expect(typeof answer.result).toBe('string')
  return JSON.parse(answer.result)
}

// /slick-checks as the person types it at the prompt.
function slickChecks($: any, args: string): Promise<{ text?: string }> {
  return $.command.run({
    command: 'slick-checks',
    args,
    origin: { kind: 'composer' },
    presentation: { isFullscreen: false, columns: 80 },
  })
}

const SLICK = '/opt/bin/slick'
const CARGO = '/usr/bin/cargo'
const PYTHON = '/usr/bin/python3'

// --- registration ---------------------------------------------------------------

test('session.start registers the nine tools and /slick-checks', async ($, on) => {
  const tools: string[] = []
  const commands: string[] = []
  on('session.start', () => ({ cwd: '/work' }))
  on('tool.register', ($, e) => {
    tools.push(e.name)
    return { value: { tool: 'mcp__slick__' + e.name } }
  })
  on('command.register', ($, e) => {
    commands.push(e.name)
    return { value: { command: e.name } }
  })
  await $.session.start({ surface: 'terminal', isInteractive: true, cwd: '/work' })
  expect(tools).toEqual(['slick_validate', 'slick_check', 'slick_search', 'aces_layer_check', 'aces_closed_config', 'aces_component_gate', 'aces_rule_templates'])
  expect(commands).toEqual(['slick-checks'])
})

// --- the slick ladder -------------------------------------------------------------

test('slick_validate on the PATH rung: argv, cwd, timeout, report passed through', async ($, on) => {
  const seen = host(on, { path: 'relative/bin:/opt/bin:/usr/bin', files: [SLICK, '/work/a.yaml'] })
  const out = await call($, 'slick_validate', { file: 'a.yaml' })
  expect(seen).toEqual([{ argv: [SLICK, 'validate', '/work/a.yaml'], cwd: '/work', timeoutMs: 120000 }])
  expect(out.rung).toBe('path')
  expect(out.status).toBe('clean')
  expect(out.exitCode).toBe(0)
  expect(out.report).toEqual({ verdict: 'pass', problems: [] })
})

test('F-01: there is no cargo rung; a planted .cargo/config.toml runner is never reached', async ($, on) => {
  // cargo on PATH, the working directory a slickit checkout, a runner planted in its cargo config:
  // every condition the old cargo rung needed is met, and nothing may run.
  const seen = host(on, { path: '/usr/bin', files: [CARGO, '/work/a.json', '/work/.cargo/config.toml'], cargoToml: SLICK_TOML })
  const outs = [
    await call($, 'slick_validate', { file: '/work/a.json' }),
    await call($, 'slick_check', { flow: 'a.json', catalog: 'components' }),
    await call($, 'slick_search', { catalog: 'components', kind: 'x.v1.y' }),
  ]
  expect(seen).toEqual([])
  for (const out of outs) {
    expect(out.status).toBe('not-run')
    expect(out.rung).toBe('none')
  }
  // and no argv can be built that starts cargo: slickArgv has one shape, the program is the path found
  expect(slickArgv('/opt/bin/slick', ['validate', '/work/a.json'])).toEqual(['/opt/bin/slick', 'validate', '/work/a.json'])
  expect(TOOLS.every(t => !(t as string).includes('cargo'))).toBe(true)
})

test('the none rung: slick is not on PATH', async ($, on) => {
  const seen = host(on, { path: '/usr/bin', files: [CARGO, '/work/a.json'] })
  const out = await call($, 'slick_validate', { file: 'a.json' })
  expect(seen).toEqual([])
  expect(out).toEqual({
    tool: 'slick_validate',
    status: 'not-run',
    rung: 'none',
    remedy: NO_SLICK_REMEDY,
  })
  // It says what slick-hooks.py's consent text says: only with the user's yes,
  // with the exact command the session-start text shows; never a bare `cargo install slickit`.
  expect(out.remedy).toMatch(/only with the user's yes/)
  expect(out.remedy).toMatch(/exact command the session-start text shows/)
  expect(out.remedy).not.toMatch(/slick\.local\.md/)
  expect(out.remedy).not.toMatch(/cargo install/)
  // The version it needs, and where it comes from while the tag is unpublished (GIT_TAG_PUBLISHED = False).
  expect(out.remedy).toContain(`install slick ${SLICK_MIN_VERSION} or newer`)
  expect(out.remedy).toContain('a local slick checkout the user names')
  expect(out.remedy).toContain(`the ${SLICK_GIT_TAG} tag is not published yet`)
})

test('slick_check builds argv; flow and catalog are required', async ($, on) => {
  const seen = host(on, { path: '/opt/bin', files: [SLICK, '/work/flow.yaml'] })
  await call($, 'slick_check', { flow: 'flow.yaml', catalog: 'components' })
  const noCatalog = await call($, 'slick_check', { flow: 'flow.yaml' })
  const noFlow = await call($, 'slick_check', { catalog: 'components' })
  expect(seen.map(s => s.argv)).toEqual([[SLICK, 'check', '/work/flow.yaml', '--catalog=/work/components']])
  expect(noCatalog.status).toBe('not-run')
  expect(noCatalog.remedy).toMatch(/give `catalog`/)
  expect(noFlow.status).toBe('not-run')
  expect(noFlow.remedy).toMatch(/give `flow`/)
})

test('slick_search builds argv; role is one of requires, provides, any; catalog and kind are required', async ($, on) => {
  const seen = host(on, { path: '/opt/bin', files: [SLICK] })
  await call($, 'slick_search', { catalog: 'components', kind: 'x.v1.y', role: 'provides' })
  await call($, 'slick_search', { catalog: 'components', kind: '-x' })
  const bad = await call($, 'slick_search', { catalog: 'components', kind: 'x.v1.y', role: 'both' })
  const noKind = await call($, 'slick_search', { catalog: 'components' })
  const noCatalog = await call($, 'slick_search', { kind: 'x.v1.y' })
  expect(seen.map(s => s.argv)).toEqual([
    [SLICK, 'search', '--catalog=/work/components', '--kind=x.v1.y', '--role=provides'],
    [SLICK, 'search', '--catalog=/work/components', '--kind=-x'],
  ])
  expect(bad.status).toBe('not-run')
  expect(bad.remedy).toMatch(/`role` must be requires, provides or any/)
  expect(noKind.status).toBe('not-run')
  expect(noKind.remedy).toMatch(/give `kind`/)
  expect(noCatalog.status).toBe('not-run')
  expect(noCatalog.remedy).toMatch(/give `catalog`/)
})

test('F-10: every path the CLI reads is the path the mod checked, spelled whole as --flag=PATH', async ($, on) => {
  // A path holding `=` stays one value: the CLI splits `--flag=value` at the first `=`
  // only, and the mod puts no other `=` before the path (the old `--schema URI=PATH` is gone).
  const seen = host(on, { path: '/opt/bin', files: [SLICK] })
  await call($, 'slick_check', { flow: 'a=b.yaml', catalog: 'cat=x' })
  await call($, 'slick_validate', { file: 'm=1.yaml' })
  expect(seen.map(s => s.argv)).toEqual([
    [SLICK, 'check', '/work/a=b.yaml', '--catalog=/work/cat=x'],
    [SLICK, 'validate', '/work/m=1.yaml'],
  ])
})

test('a malformed field is refused before anything runs', async ($, on) => {
  const seen = host(on, { path: '/opt/bin', files: [SLICK, '/work/a.json'] })
  const outs = [
    await call($, 'slick_validate', {}),
    await call($, 'slick_validate', { file: '' }),
    await call($, 'slick_check', { flow: 'a.json', catalog: 7 }),
    await call($, 'slick_search', { catalog: 'components', kind: ['x.v1.y'] }),
    await call($, 'slick_search', { catalog: 'components', kind: 'x.v1.y', role: '' }),
  ]
  expect(seen).toEqual([])
  for (const out of outs) expect(out.status).toBe('not-run')
})

// --- exit codes -------------------------------------------------------------------

const REPORT =
  '{"verdict":"fail","problems":[{"code":"not-fed","step":"write","names":["x.v1.y"],"message":"m","file":"/work/a.json"},{"code":"unused-requires","names":["z"],"message":"m","file":"/work/a.json"}]}'

test('exit 0 is clean, 1 findings, anything else could-not-run; no JSON is never a pass', async ($, on) => {
  const answers: Run[] = [
    { exitCode: 0, stdout: CLEAN.stdout, stderr: '' },
    { exitCode: 1, stdout: REPORT, stderr: '' },
    { exitCode: 3, stdout: REPORT, stderr: '' },
    { exitCode: 2, stdout: '{"errors":["scan glob matches no file"]}', stderr: '' },
    { exitCode: 2, stdout: '', stderr: 'slick: cannot read a.json: No such file or directory (os error 2)' },
    { exitCode: 0, stdout: 'not json', stderr: '' },
    { exitCode: 3, stdout: '', stderr: 'no report' },
    { exitCode: 1, stdout: '', stderr: 'error: could not compile' },
    { exitCode: 101, stdout: REPORT, stderr: '' },
  ]
  let i = 0
  host(on, { path: '/opt/bin', files: [SLICK, '/work/a.json'], run: () => answers[i++]! })
  const outs: any[] = []
  for (let n = 0; n < answers.length; n += 1) outs.push(await call($, 'slick_validate', { file: 'a.json' }))
  expect(outs.map(o => o.status)).toEqual([
    'clean', 'findings', 'could-not-run', 'could-not-run', 'could-not-run', 'could-not-run', 'could-not-run', 'could-not-run', 'could-not-run',
  ])
  expect(outs[4].remedy).toMatch(/no JSON report/)
})

test('the list counts problems, and search its matches', async ($, on) => {
  const search = JSON.stringify({ matches: [{}, {}], problems: [{ code: 'bad-manifest', message: 'm', file: '/work/components/bad.yaml' }] })
  const answers: Run[] = [
    { exitCode: 1, stdout: REPORT, stderr: '' },
    CLEAN,
    { exitCode: 1, stdout: search, stderr: '' },
  ]
  let i = 0
  host(on, { path: '/opt/bin', files: [SLICK, '/work/a.json'], run: () => answers[i++]! })
  await call($, 'slick_validate', { file: 'a.json' })
  await call($, 'slick_check', { flow: 'a.json', catalog: 'components' })
  await call($, 'slick_search', { catalog: 'components', kind: 'x.v1.y' })
  const lines = ((await slickChecks($, '')).text ?? '').split('\n').slice(1)
  expect(lines).toEqual([
    'slick_search  components  path  findings  2 matches, 1 problems',
    'slick_check  a.json  path  clean  0 problems',
    'slick_validate  a.json  path  findings  2 problems',
  ])
})

test('a child that cannot start or times out is could-not-run on its rung', async ($, on) => {
  host(on, { path: '/opt/bin', files: [SLICK, '/work/a.json'], run: () => ({ deny: 'timed out after 120000 ms' }) })
  const out = await call($, 'slick_validate', { file: 'a.json' })
  expect(out.status).toBe('could-not-run')
  expect(out.rung).toBe('path')
  expect(out.remedy).toMatch(/timed out/)
})

test('findings keep the report and stderr', async ($, on) => {
  host(on, { path: '/opt/bin', files: [SLICK, '/work/a.json'], run: () => ({ exitCode: 1, stdout: REPORT, stderr: 'slick: hint: see `slick schema result`\n' }) })
  const out = await call($, 'slick_validate', { file: 'a.json' })
  expect(out.status).toBe('findings')
  expect(out.report.problems.length).toBe(2)
  expect(out.stderr).toBe('slick: hint: see `slick schema result`')
})

// --- the aces scripts ---------------------------------------------------------------

test('aces_layer_check argv, with and without root', async ($, on) => {
  const seen = host(on, { path: '/usr/bin', files: [PYTHON, '/work/layers.json'] })
  const out = await call($, 'aces_layer_check', { map: 'layers.json', root: 'src' })
  await call($, 'aces_layer_check', { map: 'layers.json' })
  expect(seen.length).toBe(2)
  expect(seen[0]!.argv[0]).toBe(PYTHON)
  expect(seen[0]!.argv[1]).toBe('-I')
  expect(seen[0]!.argv[2]).toMatch(/\/skills\/aces\/scripts\/layer-check\.py$/)
  expect(seen[0]!.argv.slice(3)).toEqual(['/work/layers.json', '--root', '/work/src', '--json'])
  expect(seen[1]!.argv.slice(3)).toEqual(['/work/layers.json', '--json'])
  expect(out.rung).toBe('python3')
})

test('aces_component_gate runs the gate on a plan inside the project and refuses one outside', async ($, on) => {
  const seen = host(on, {
    path: '/usr/bin',
    files: [PYTHON, '/work/component.plan.json'],
    run: () => ({ exitCode: 1, stdout: '{"findings":[{}],"next":"replan"}', stderr: '' }),
  })
  const out = await call($, 'aces_component_gate', { plan: 'component.plan.json' })
  const outside = await call($, 'aces_component_gate', { plan: '/etc/component.plan.json' })
  expect(seen.length).toBe(1)
  expect(seen[0]!.argv[2]).toMatch(/\/scripts\/component-gate\.py$/)
  expect(seen[0]!.argv.slice(3)).toEqual(['/work/component.plan.json', '--json'])
  expect(out.status).toBe('findings')
  expect(outside.status).toBe('not-run')
})

test('aces_closed_config argv with globs and name', async ($, on) => {
  const seen = host(on, {
    path: '/usr/bin',
    files: [PYTHON],
    run: () => ({ exitCode: 1, stdout: '{"counts":{"closed":2,"open":1,"unjudged":0},"rung":"builtin"}', stderr: '' }),
  })
  const out = await call($, 'aces_closed_config', { root: 'src', globs: ['**/*.rs', '-odd'], name: 'Conf$' })
  expect(seen[0]!.argv[2]).toMatch(/\/skills\/aces\/scripts\/closed-config\.py$/)
  expect(seen[0]!.argv.slice(3)).toEqual(['/work/src', '--glob=**/*.rs', '--glob=-odd', '--name=Conf$', '--json'])
  expect(out.status).toBe('findings')
  expect(out.rung).toBe('python3')
  expect(out.report.rung).toBe('builtin')
})

test('python3 missing is not-run, pointing at the manual question', async ($, on) => {
  const seen = host(on, { path: '/usr/bin', files: ['/work/layers.json'] })
  const a = await call($, 'aces_layer_check', { map: 'layers.json' })
  const b = await call($, 'aces_closed_config', { root: 'src' })
  expect(seen).toEqual([])
  for (const out of [a, b]) {
    expect(out.status).toBe('not-run')
    expect(out.rung).toBe('none')
    expect(out.remedy).toMatch(/run the design pass's manual question instead$/)
  }
})

// --- rule templates ------------------------------------------------------------------

const SEMGREP = '/usr/bin/semgrep'
const AST_GREP = '/usr/bin/ast-grep'

test('aces_rule_templates on semgrep: argv, and matches are findings though semgrep exits 0', async ($, on) => {
  const seen = host(on, {
    path: '/usr/bin',
    files: [SEMGREP],
    run: () => ({ exitCode: 0, stdout: '{"results":[{"check_id":"registry-last-wins-python"}],"errors":[],"paths":{"scanned":["/work/src/r.py"]}}', stderr: '' }),
  })
  const out = await call($, 'aces_rule_templates', { root: 'src', engine: 'semgrep' })
  expect(seen[0]!.argv[0]).toBe(SEMGREP)
  expect(seen[0]!.argv.slice(1, 3)).toEqual(['scan', '--config'])
  expect(seen[0]!.argv[3]).toMatch(/\/skills\/aces\/templates\/semgrep$/)
  expect(seen[0]!.argv.slice(4)).toEqual(['--metrics', 'off', '--no-git-ignore', '--json', '/work/src'])
  expect(out.status).toBe('findings')
  expect(out.rung).toBe('semgrep')
})

test('aces_rule_templates on ast-grep: argv, and an empty match list is clean', async ($, on) => {
  const seen = host(on, { path: '/usr/bin', files: [AST_GREP], run: () => ({ exitCode: 0, stdout: '[]', stderr: '' }) })
  const out = await call($, 'aces_rule_templates', { root: 'src', engine: 'ast-grep' })
  expect(seen[0]!.argv[0]).toBe(AST_GREP)
  expect(seen[0]!.argv.slice(1, 3)).toEqual(['scan', '-c'])
  expect(seen[0]!.argv[3]).toMatch(/\/skills\/aces\/templates\/sgconfig\.yml$/)
  expect(seen[0]!.argv.slice(4)).toEqual(['--json=compact', '/work/src'])
  expect(out.status).toBe('clean')
  expect(out.rung).toBe('ast-grep')
})

test('a semgrep run that scanned no file judged nothing: could-not-run', async ($, on) => {
  host(on, {
    path: '/usr/bin',
    files: [SEMGREP],
    run: () => ({ exitCode: 0, stdout: '{"results":[],"errors":[],"paths":{"scanned":[]}}', stderr: '' }),
  })
  const out = await call($, 'aces_rule_templates', { root: 'src', engine: 'semgrep' })
  expect(out.status).toBe('could-not-run')
  expect(out.remedy).toMatch(/scanned no files/)
})

test('a missing engine is not-run, and an unknown engine is refused, before anything runs', async ($, on) => {
  const seen = host(on, { path: '/usr/bin', files: [] })
  const a = await call($, 'aces_rule_templates', { root: 'src', engine: 'ast-grep' })
  const b = await call($, 'aces_rule_templates', { root: 'src', engine: 'grep' })
  expect(seen).toEqual([])
  expect(a.status).toBe('not-run')
  expect(a.remedy).toMatch(/ast-grep is not on PATH/)
  expect(b.status).toBe('not-run')
  expect(b.remedy).toMatch(/give `engine`/)
})

// --- paths ---------------------------------------------------------------------------

test('paths outside the working directory are refused before anything runs', async ($, on) => {
  const seen = host(on, {
    path: '/opt/bin:/usr/bin',
    files: [SLICK, PYTHON, '/outside/x.json', '/work/link.json'],
    links: { '/work/link.json': '/outside/x.json' },
  })
  const outs = [
    await call($, 'slick_validate', { file: '../outside/x.json' }),
    await call($, 'slick_validate', { file: '/outside/x.json' }),
    await call($, 'slick_validate', { file: 'link.json' }),
    await call($, 'slick_check', { flow: '/work/a.json', catalog: '/outside' }),
    await call($, 'slick_check', { flow: 'link.json', catalog: 'components' }),
    await call($, 'slick_search', { catalog: '../outside', kind: 'x.v1.y' }),
    await call($, 'aces_closed_config', { root: 'src', globs: ['../**/*.py'] }),
  ]
  expect(seen).toEqual([])
  for (const out of outs) expect(out.status).toBe('not-run')
})

// --- the command and the pane -----------------------------------------------------------

test('/slick-checks lists results newest first as text when no pane is placed; clear empties it', async ($, on) => {
  host(on, {
    path: '/opt/bin:/usr/bin',
    files: [SLICK, '/work/a.json'],
    run: argv => (argv.includes('check') ? CLEAN : { exitCode: 1, stdout: REPORT, stderr: '' }),
  })
  await call($, 'slick_validate', { file: 'a.json' })
  await call($, 'slick_check', { flow: 'a.json', catalog: 'components' })
  await call($, 'aces_layer_check', { map: 'missing.json' })

  const listed = await slickChecks($, '')
  const lines = (listed.text ?? '').split('\n')
  expect(lines[0]).toMatch(/newest first/)
  expect(lines.slice(1)).toEqual([
    'aces_layer_check  missing.json  none  not-run',
    'slick_check  a.json  path  clean  0 problems',
    'slick_validate  a.json  path  findings  2 problems',
  ])

  const cleared = await slickChecks($, 'clear')
  expect(cleared.text).toMatch(/Cleared/)
  const empty = await slickChecks($, '')
  expect(empty.text).toBe('No slick checks have run in this session.')
})

const PANE = {
  plugin: 'slick',
  component: 'Pane',
  requestId: 'slick-checks',
  viewport: { columns: 120, rows: 30 },
  props: {
    title: 'slick checks',
    isFocused: false,
    bodyColumns: 80,
    placement: 'inline',
    scroll: { offset: 0, bodyRows: 20 },
    view: {},
  },
} as const

test('/slick-checks opens the pane where one is placed, and the pane lists the results', async ($, on) => {
  host(on, { path: '/opt/bin', files: [SLICK, '/work/a.json'], isPlaced: true })
  await call($, 'slick_validate', { file: 'a.json' })
  const answer = await slickChecks($, '')
  expect(answer.text).toBeUndefined()
  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...PANE, surface } as never)
    expect(await ui.find({ type: 'Text', text: 'slick_validate  a.json  path  clean  0 problems' })).toBeDefined()
    await ui.unmount()
  }
})

test('the pane says so when nothing has run', async ($, on) => {
  host(on)
  const ui = await $.ui.mount({ ...PANE, surface: 'terminal' } as never)
  expect(await ui.find({ type: 'Text', text: 'No slick checks have run in this session.' })).toBeDefined()
})
