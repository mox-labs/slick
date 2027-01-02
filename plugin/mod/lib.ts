// Pure helpers for the slick mod: argument vectors, exit-code mapping, path
// folding, and the short summaries the /slick-checks list shows.
//
// Nothing here takes `$`. The engine's static scan refuses a `$` passed into a
// function imported from another file, so every call on `$` lives in
// register.tsx, and everything that can be decided without the host lives here,
// where tests can call it directly.
//
// Paths are POSIX (`/`-separated, `:`-separated PATH). The mod is not written
// for Windows.

import type { SlickCheck } from '../types'

/** The tools this mod registers, by their short names. */
export const TOOLS = [
  'slick_validate',
  'slick_check',
  'slick_search',
  'aces_layer_check',
  'aces_closed_config',
  'aces_component_gate',
  'aces_rule_templates',
] as const
export type ToolName = (typeof TOOLS)[number]

/** The tools that run the slick CLI (the rest run the aces scripts). */
export const SLICK_TOOLS = ['slick_validate', 'slick_check', 'slick_search'] as const
export type SlickTool = (typeof SLICK_TOOLS)[number]

/**
 * What a tool's result says about the check:
 * - `clean`: the check ran and judged everything it was asked to; exit 0.
 * - `findings`: the check ran and reported problems; exit 1.
 * - `could-not-run`: the check was started but produced no verdict (exit 2,
 *   any other exit, a timeout, or output that is not the JSON report).
 * - `not-run`: nothing was started (no runner found, or the input was refused).
 */
export type Status = 'clean' | 'findings' | 'could-not-run' | 'not-run'

/** Which runner a tool used. `none` means nothing ran. */
export type Rung = 'path' | 'python3' | 'semgrep' | 'ast-grep' | 'none'

/** The engines that run the aces rule templates. */
export const ENGINES = ['semgrep', 'ast-grep'] as const
export type Engine = (typeof ENGINES)[number]

/** What every tool answers, serialized as the tool's result. */
export type ToolOutcome = {
  tool: ToolName
  status: Status
  rung: Rung
  /** The child's exit code, when a child ran and exited. */
  exitCode?: number
  /** The script's or CLI's JSON report, passed through unchanged. */
  report?: unknown
  /** The child's standard error, when it wrote any (cut to 4000 characters). */
  stderr?: string
  /** Why nothing ran, or why no verdict came back, and what to do about it. */
  remedy?: string
}

/** An already-built binary or a Python script. */
export const RUN_TIMEOUT_MS = 120_000

/**
 * The slick this mod's argv shapes are written for, and where it comes from. These
 * mirror MIN_VERSION, GIT_TAG and GIT_TAG_PUBLISHED in scripts/slick-hooks.py, which
 * renders the one install command; tests/slick-e2e.spec.ts fails when they drift.
 */
export const SLICK_MIN_VERSION = '0.4.0-alpha.1'
export const SLICK_GIT_TAG = 'v0.4.0-alpha.1'
export const SLICK_GIT_TAG_PUBLISHED = false

/**
 * Says what scripts/slick-hooks.py `consent_text()` says: nothing is installed
 * without the user's yes, given at user level (never read from a repository), and
 * the only command is the fixed argv the hook renders: from a local checkout until
 * the tag is published. No bare `cargo install slickit`.
 */
export const NO_SLICK_REMEDY =
  `install slick ${SLICK_MIN_VERSION} or newer, only with the user's yes, using the exact command the session-start text shows: ` +
  (SLICK_GIT_TAG_PUBLISHED
    ? `a build of the ${SLICK_GIT_TAG} tag, or of a local slick checkout the user names `
    : `a build of a local slick checkout the user names (the ${SLICK_GIT_TAG} tag is not published yet) `) +
  '(consent is kept at user level, never in the repository); until then every slick check is not run'
export const noEngineRemedy = (engine: Engine): string =>
  `${engine} is not on PATH, so the rule templates did not run; install it, or ask the review question the rule answers by hand (aces references/checks.md)`
export const NO_SCAN_REMEDY =
  'semgrep scanned no files: its default ignore list skips paths under tests/, and a project .semgrepignore may skip more; nothing was judged'
export const NO_PYTHON_REMEDY =
  'install python3 and make it reachable on PATH; until then, run the design pass\'s manual question instead'

/**
 * Map an exit code and parsed report to a status. No report is never a pass, and any exit but 0 and 1 is could-not-run.
 */
export function statusOf(exitCode: number, report: unknown): Status {
  if (report === undefined) return 'could-not-run'
  if (exitCode === 0) return 'clean'
  if (exitCode === 1) return 'findings'
  return 'could-not-run'
}

/** The JSON object a run printed, or undefined when stdout is not one. */
export function parseReport(stdout: string): unknown {
  try {
    const value: unknown = JSON.parse(stdout)
    return typeof value === 'object' && value !== null ? value : undefined
  } catch {
    return undefined
  }
}

/** The outcome of a child that ran to its exit. */
export function outcomeOf(
  tool: ToolName,
  rung: Rung,
  run: { exitCode: number; stdout: string; stderr: string },
): ToolOutcome {
  const report = parseReport(run.stdout)
  const status = statusOf(run.exitCode, report)
  const out: ToolOutcome = { tool, status, rung, exitCode: run.exitCode }
  if (report !== undefined) out.report = report
  const stderr = run.stderr.trim()
  if (stderr !== '') out.stderr = stderr.length > 4000 ? stderr.slice(0, 4000) + ' [cut]' : stderr
  if (status === 'could-not-run') {
    out.remedy =
      report === undefined
        ? 'the check printed no JSON report; read stderr for why'
        : 'the check could not judge everything it was asked to; read the report\'s problems or errors, and stderr'
  }
  return out
}

/** The outcome when nothing ran. */
export function notRun(tool: ToolName, remedy: string): ToolOutcome {
  return { tool, status: 'not-run', rung: 'none', remedy }
}

/** The outcome when a child was started and the call failed (timeout, could not start). */
export function failedToRun(tool: ToolName, rung: Rung, message: string): ToolOutcome {
  return { tool, status: 'could-not-run', rung, remedy: 'the run failed: ' + message }
}

// --- argument vectors --------------------------------------------------------

/** Everything the slick tools take; each tool reads the fields it names. */
export type SlickInput = {
  /** The document (validate) or the flow (check), in JSON or YAML. */
  file?: string
  /** A directory of manifests, flows used as steps among them (check, search). */
  catalog?: string
  /** The type of data, or the condition (search). */
  kind?: string
  role?: string
}

/** The values of `role` that `slick search` takes. */
export const ROLES = ['requires', 'provides', 'any'] as const

/**
 * slick's own arguments for a tool, everything after the program. Every flag
 * value is spelled `--flag=value`, so a value that starts with `-` is never read as another option; the positional is a path the mod
 * has made absolute, so it starts with `/`. The JSON on stdout needs no flag:
 * the CLI always prints it.
 */
export function slickArgs(tool: SlickTool, input: SlickInput): string[] {
  const flag = (name: string, value: string | undefined): string[] =>
    value === undefined ? [] : [`--${name}=${value}`]
  const file = input.file ?? ''
  switch (tool) {
    case 'slick_validate':
      return ['validate', file]
    case 'slick_check':
      return ['check', file, ...flag('catalog', input.catalog)]
    case 'slick_search':
      return ['search', ...flag('catalog', input.catalog), ...flag('kind', input.kind), ...flag('role', input.role)]
  }
}

/**
 * The full argv for slick: the absolute path of a `slick` found on PATH, then its
 * arguments. There is no other way to start slick: no `cargo run`, which would
 * run the working directory's `.cargo/config.toml` runner and `build.rs`.
 */
export function slickArgv(bin: string, args: readonly string[]): string[] {
  return [bin, ...args]
}

/** `python3 -I layer-check.py MAP [--root R] --json` */
export function layerCheckArgv(python: string, script: string, map: string, root?: string): string[] {
  return [python, '-I', script, map, ...(root === undefined ? [] : ['--root', root]), '--json']
}

/** `python3 -I component-gate.py PLAN --json` */
export function componentGateArgv(python: string, script: string, plan: string): string[] {
  return [python, '-I', script, plan, '--json']
}

/**
 * `python3 -I closed-config.py ROOT [--glob=G]... [--name=N] --json`. The
 * `=` form keeps a value that starts with `-` from being read as an option.
 */
export function closedConfigArgv(
  python: string,
  script: string,
  root: string,
  globs: readonly string[],
  name?: string,
): string[] {
  return [
    python, '-I', script, root,
    ...globs.map(g => '--glob=' + g),
    ...(name === undefined ? [] : ['--name=' + name]),
    '--json',
  ]
}

/**
 * `semgrep scan --config <templates/semgrep> --metrics off --no-git-ignore --json ROOT`.
 * `--no-git-ignore` lets a file not yet added to git be judged; the rules come only
 * from the plugin's own templates folder.
 */
export function semgrepArgv(bin: string, configDir: string, root: string): string[] {
  return [bin, 'scan', '--config', configDir, '--metrics', 'off', '--no-git-ignore', '--json', root]
}

/** `ast-grep scan -c <templates/sgconfig.yml> --json=compact ROOT` */
export function astGrepArgv(bin: string, sgconfig: string, root: string): string[] {
  return [bin, 'scan', '-c', sgconfig, '--json=compact', root]
}

/**
 * The outcome of a rule-template run. Both engines exit 0 when warning-level rules
 * match, so the status comes from the report: semgrep's object (results, errors,
 * paths.scanned) or ast-grep's array of matches, kept under `matches`. A semgrep run
 * that scanned no file judged nothing and is could-not-run.
 */
export function templatesOutcome(
  engine: Engine,
  run: { exitCode: number; stdout: string; stderr: string },
): ToolOutcome {
  const out: ToolOutcome = { tool: 'aces_rule_templates', status: 'could-not-run', rung: engine, exitCode: run.exitCode }
  const stderr = run.stderr.trim()
  if (stderr !== '') out.stderr = stderr.length > 4000 ? stderr.slice(0, 4000) + ' [cut]' : stderr
  let parsed: unknown
  try {
    parsed = JSON.parse(run.stdout)
  } catch {
    out.remedy = 'the engine printed no JSON report; read stderr for why'
    return out
  }
  if (engine === 'ast-grep') {
    if (!Array.isArray(parsed) || run.exitCode > 1) {
      out.remedy = 'ast-grep did not return its match list; read stderr for why'
      return out
    }
    // Its match list does not say what it read, so an empty one over a tree with no Rust looks the same.
    out.report = { engine, matches: parsed, lost: 'ast-grep does not report which files it read: no match proves nothing where there is no .rs file' }
    out.status = parsed.length > 0 ? 'findings' : 'clean'
    return out
  }
  const r = (typeof parsed === 'object' && parsed !== null ? parsed : {}) as Record<string, unknown>
  out.report = { engine, ...r }
  const paths = (typeof r['paths'] === 'object' && r['paths'] !== null ? r['paths'] : {}) as Record<string, unknown>
  if (lengthOf(r['errors']) > 0) {
    out.remedy = "semgrep reported errors; read the report's errors"
  } else if (lengthOf(paths['scanned']) === 0) {
    out.remedy = NO_SCAN_REMEDY
  } else {
    out.status = lengthOf(r['results']) > 0 ? 'findings' : 'clean'
  }
  return out
}

// --- paths ---------------------------------------------------------------------

/** `p` made absolute against `cwd`, with `.` and `..` folded (no file system). */
export function absolutize(cwd: string, p: string): string {
  const joined = p.startsWith('/') ? p : cwd + '/' + p
  const parts: string[] = []
  for (const seg of joined.split('/')) {
    if (seg === '' || seg === '.') continue
    if (seg === '..') parts.pop()
    else parts.push(seg)
  }
  return '/' + parts.join('/')
}

/** Whether absolute path `p` is `root` or lies under it. */
export function isInside(root: string, p: string): boolean {
  const r = root.replace(/\/+$/, '')
  return r === '' || p === r || p.startsWith(r + '/')
}

/** A glob that could reach outside the root it is read against. */
export function globEscapes(glob: string): boolean {
  return glob.startsWith('/') || glob.split('/').includes('..')
}

/** The plugin's folder: `$.plugin.root`, without a trailing `.claude-plugin` if it carries one. */
export function pluginDir(root: string): string {
  return root.replace(/\/+$/, '').replace(/\/\.claude-plugin$/, '')
}

/** The parent folder of an absolute path. */
export function parentOf(p: string): string {
  const cut = p.replace(/\/+$/, '').lastIndexOf('/')
  return cut <= 0 ? '/' : p.slice(0, cut)
}

// --- tool input ------------------------------------------------------------------

/** A non-empty string field of a tool's input, or undefined. */
export function readString(input: Record<string, unknown>, key: string): string | undefined {
  const v = input[key]
  return typeof v === 'string' && v !== '' ? v : undefined
}

/** A string-list field of a tool's input: `[]` when absent, undefined when malformed. */
export function readStrings(input: Record<string, unknown>, key: string): string[] | undefined {
  const v = input[key]
  if (v === undefined) return []
  if (!Array.isArray(v) || !v.every(s => typeof s === 'string' && s !== '')) return undefined
  return v as string[]
}

/**
 * A slick tool's input, read and checked for what the tool needs, or why it is
 * refused. Nothing is run for a refusal. The flow is named `flow` in check's
 * input and the document `file` in the others; both land in `file` here.
 */
export function readSlickInput(tool: SlickTool, input: Record<string, unknown>): { input: SlickInput } | { refuse: string } {
  const out: SlickInput = {}
  const need = (key: string, hint: string): string | undefined =>
    readString(input, key) === undefined ? `give \`${key}\`, ${hint}` : undefined
  const bad = (key: string, shape: string): { refuse: string } => ({ refuse: `\`${key}\` must be ${shape}` })
  const required = (pairs: readonly (readonly [keyof SlickInput, string, string])[]): string | undefined => {
    for (const [field, key, hint] of pairs) {
      const why = need(key, hint)
      if (why !== undefined) return why
      out[field] = readString(input, key) as string
    }
    return undefined
  }

  const fileKey = tool === 'slick_check' ? 'flow' : 'file'
  const fileHint: Record<SlickTool, string> = {
    slick_validate: 'the manifest or flow to read (JSON or YAML)',
    slick_check: 'the flow (JSON or YAML)',
    slick_search: '',
  }
  if (tool !== 'slick_search') {
    const why = required([['file', fileKey, fileHint[tool]]])
    if (why !== undefined) return { refuse: why }
  }
  if (tool === 'slick_check' || tool === 'slick_search') {
    const why = required([['catalog', 'catalog', 'a directory of manifests']])
    if (why !== undefined) return { refuse: why }
  }
  if (tool === 'slick_search') {
    const why = required([['kind', 'kind', 'the type to search for']])
    if (why !== undefined) return { refuse: why }
    if (input['role'] !== undefined) {
      const role = readString(input, 'role')
      if (role === undefined || !(ROLES as readonly string[]).includes(role)) return bad('role', 'requires, provides or any')
      out.role = role
    }
  }
  return { input: out }
}

/** The file paths a slick input names, in a fixed order `withPaths` reads back. */
export function pathsOf(input: SlickInput): string[] {
  return [input.file, input.catalog].filter((p): p is string => p !== undefined)
}

/** `input` with each path replaced, in the order `pathsOf` listed them. */
export function withPaths(input: SlickInput, placed: readonly string[]): SlickInput {
  let i = 0
  const next = (): string => placed[i++] as string
  const out: SlickInput = { ...input }
  if (input.file !== undefined) out.file = next()
  if (input.catalog !== undefined) out.catalog = next()
  return out
}

/** An error's message, whatever was thrown. */
export function messageOf(err: unknown): string {
  return err instanceof Error ? err.message : String(err)
}

// --- summaries -----------------------------------------------------------------

function lengthOf(value: unknown): number {
  return Array.isArray(value) ? value.length : 0
}

/** A short count of what a report holds, for the /slick-checks list. */
export function countsOf(tool: ToolName, report: unknown): string {
  if (typeof report !== 'object' || report === null) return ''
  const r = report as Record<string, unknown>
  switch (tool) {
    case 'slick_validate':
    case 'slick_check':
      return `${lengthOf(r['problems'])} problems`
    case 'slick_search':
      return `${lengthOf(r['matches'])} matches, ${lengthOf(r['problems'])} problems`
    case 'aces_layer_check':
      return `${lengthOf(r['findings'])} findings, ${lengthOf(r['errors'])} errors`
    case 'aces_closed_config': {
      const c = (typeof r['counts'] === 'object' && r['counts'] !== null ? r['counts'] : {}) as Record<string, unknown>
      return `${Number(c['closed'] ?? 0)} closed, ${Number(c['open'] ?? 0)} open, ${Number(c['unjudged'] ?? 0)} unjudged`
    }
    case 'aces_component_gate':
      return `${lengthOf(r['findings'])} findings, ${lengthOf(r['questions'])} questions, next: ${String(r['next'] ?? '')}`
    case 'aces_rule_templates':
      return r['engine'] === 'ast-grep'
        ? `${lengthOf(r['matches'])} matches`
        : `${lengthOf(r['results'])} matches, ${lengthOf(r['errors'])} errors`
  }
}

/** The list entry for one outcome. */
export function checkOf(outcome: ToolOutcome, target: string): SlickCheck {
  return {
    tool: outcome.tool,
    target,
    rung: outcome.rung,
    status: outcome.status,
    counts: countsOf(outcome.tool, outcome.report),
  }
}

/** One pane row: the check's fields, the target cut to fit `columns`. */
export function rowOf(c: SlickCheck, columns: number): string {
  const rest = [c.rung, c.status, c.counts].filter(s => s !== '').join('  ')
  const room = Math.max(12, columns - c.tool.length - rest.length - 4)
  const target = c.target.length > room ? '…' + c.target.slice(c.target.length - room + 1) : c.target
  return `${c.tool}  ${target}  ${rest}`
}

/** One line per check, newest first, for the command's text answer. */
export function formatChecks(checks: readonly SlickCheck[]): string {
  if (checks.length === 0) return 'No slick checks have run in this session.'
  const lines = checks.map(c =>
    [c.tool, c.target, c.rung, c.status, c.counts].filter(s => s !== '').join('  '),
  )
  return `slick checks, newest first (tool, target, rung, status, counts):\n${lines.join('\n')}`
}
