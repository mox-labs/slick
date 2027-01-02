// The slick mod: nine tools Claude can call to run slick's own checks, and a
// /slick-checks command that lists this session's results.
//
// Tools (listed as mcp__slick__<name>):
//   slick_validate, slick_check, slick_search
//     -> the slick 0.4.0-alpha.1 CLI (it prints JSON always), found only as an
//     absolute `slick` on PATH (never `cargo run`: that would run the working
//     directory's `.cargo/config.toml` runner and `build.rs`, unprompted):
//     path   `slick` on PATH
//     none   nothing ran; the result says how to get slick
//   aces_layer_check, aces_closed_config, aces_component_gate  -> the aces scripts, under
//     `python3 -I`; rung `none` when python3 is not on PATH.
//   aces_rule_templates  -> the aces rule templates, on the engine
//     asked for: `semgrep` or `ast-grep` on PATH, else rung `none`.
//
// Every result is { tool, status, rung, exitCode?, report?, stderr?, remedy? }:
// the CLI's or script's JSON passes through unchanged under `report`. It is
// nested rather than spread because the reports carry keys of their own named
// `status` (slick's verdict) and `rung` (closed-config's).
//
// Mods are not sandboxed, and a tool.call hook that answers its own tool runs
// without a permission prompt. So the module runs a fixed set of argv shapes
// (lib.ts builds them), never through a shell, and only on paths inside the
// session's working directory (`$.session.cwd()`), checked both as spelled and
// with symbolic links resolved. Nothing draws unprompted: the pane opens only
// when the person runs /slick-checks.

import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { SlickCheck } from '../types'
import {
  NO_PYTHON_REMEDY,
  NO_SLICK_REMEDY,
  RUN_TIMEOUT_MS,
  ENGINES,
  absolutize,
  astGrepArgv,
  checkOf,
  closedConfigArgv,
  failedToRun,
  formatChecks,
  globEscapes,
  isInside,
  componentGateArgv,
  layerCheckArgv,
  messageOf,
  notRun,
  outcomeOf,
  parentOf,
  pluginDir,
  readString,
  readStrings,
  rowOf,
  slickArgs,
  noEngineRemedy,
  pathsOf,
  readSlickInput,
  withPaths,
  semgrepArgv,
  slickArgv,
  templatesOutcome,
} from './lib.ts'
import type { Engine, SlickTool, ToolName, ToolOutcome } from './lib.ts'

const PANE = 'slick-checks'
const checks = atom({ plugin: 'slick', key: 'checks' } as const, [])

const PATHS = { type: 'array', items: { type: 'string' } }
const NOT_RUN =
  'status "not-run" means nothing ran and there is no verdict; "could-not-run" means the check started but returned none.'
const RESULT =
  'a verdict (pass or fail) and problems, each with a code, the step and names it is about, the file, and a message that says what would put it right.'

const SPECS = [
  {
    name: 'slick_validate',
    description:
      'Reads one slick manifest or flow, JSON or YAML, on its own (`slick validate`) and returns ' + RESULT + ' ' +
      'The result names the rung it ran on (path, or none); ' + NOT_RUN,
    inputSchema: {
      type: 'object',
      properties: {
        file: { type: 'string', description: 'The document (JSON or YAML), inside the working directory.' },
      },
      required: ['file'],
      additionalProperties: false,
    },
  },
  {
    name: 'slick_check',
    description:
      'Checks a flow against the manifests in a catalog (`slick check`) and returns ' + RESULT + ' ' +
      'A pass says each step is preceded by what it requires. It says nothing of what a component does when it runs, or of what is inside its config. ' +
      'The result names the rung it ran on (path, or none); ' + NOT_RUN,
    inputSchema: {
      type: 'object',
      properties: {
        flow: { type: 'string', description: 'The flow (JSON or YAML), inside the working directory.' },
        catalog: { type: 'string', description: 'A directory of manifests, with any flow used as a step, inside the working directory (--catalog).' },
      },
      required: ['flow', 'catalog'],
      additionalProperties: false,
    },
  },
  {
    name: 'slick_search',
    description:
      'Finds every command and flow in a catalog that requires or provides a type (`slick search`): each match names the component, the config type a step is written with, the role and the description; problems name catalog files that did not load. ' +
      'The result names the rung it ran on (path, or none); ' + NOT_RUN,
    inputSchema: {
      type: 'object',
      properties: {
        catalog: { type: 'string', description: 'A directory of manifests to search, inside the working directory (--catalog).' },
        kind: { type: 'string', description: 'The type of data, such as recon.v1.QueryRows (--kind).' },
        role: { type: 'string', enum: ['requires', 'provides', 'any'], description: 'Which side to search (--role; default any).' },
      },
      required: ['catalog', 'kind'],
      additionalProperties: false,
    },
  },
  {
    name: 'aces_layer_check',
    description:
      "Checks that a source tree's imports point the way a layer map allows (aces layer-check.py) and returns its JSON report; exit 2 (a dead glob, an unclaimed file) is could-not-run, never a pass. " +
      'The result names the rung it ran on (python3, or none); ' + NOT_RUN,
    inputSchema: {
      type: 'object',
      properties: {
        map: { type: 'string', description: 'The layer map JSON.' },
        root: { type: 'string', description: "The source root (default: the map's directory)." },
      },
      required: ['map'],
      additionalProperties: false,
    },
  },
  {
    name: 'aces_closed_config',
    description:
      'Checks that config types refuse unknown fields (pydantic, dataclasses, msgspec, serde, zod; aces closed-config.py) and returns its JSON report. ' +
      'The result names the rung it ran on (python3, or none); ' + NOT_RUN,
    inputSchema: {
      type: 'object',
      properties: {
        root: { type: 'string', description: 'The folder to read.' },
        globs: { ...PATHS, description: 'Files to read, relative to root (default: Python, Rust and TypeScript sources).' },
        name: { type: 'string', description: 'A regex for config type names (default: (Config|Options|Settings)$).' },
      },
      required: ['root'],
      additionalProperties: false,
    },
  },
  {
    name: 'aces_component_gate',
    description:
      "Compares what was built with its component.plan.json (aces component-gate.py): the plan's own gaps, imports the plan does not allow, files no part claims, and faults that spread to later additions. " +
      'Returns the findings, what changed since the last round and the next step (build, replan, ask or review), with the tests to run and the questions left for a reader; it runs none of them. ' +
      'The result names the rung it ran on (python3, or none); ' + NOT_RUN,
    inputSchema: {
      type: 'object',
      properties: { plan: { type: 'string', description: "The component.plan.json, in the component's root folder." } },
      required: ['plan'],
      additionalProperties: false,
    },
  },
  {
    name: 'aces_rule_templates',
    description:
      "Runs the aces rule templates (closed config types, last-wins registries, framework types in ports, telemetry installed outside the root) over a folder with semgrep (Python rules) or ast-grep (Rust rules), and returns the engine's JSON. A semgrep run that scanned no file is could-not-run. " +
      'The result names the rung it ran on (semgrep, ast-grep, or none); ' + NOT_RUN,
    inputSchema: {
      type: 'object',
      properties: {
        root: { type: 'string', description: 'The folder to scan, inside the working directory.' },
        engine: { type: 'string', enum: ['semgrep', 'ast-grep'], description: 'semgrep for the Python templates, ast-grep for the Rust ones.' },
      },
      required: ['root', 'engine'],
      additionalProperties: false,
    },
  },
]

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    for (const spec of SPECS) await $.tool.register(spec)
    try {
      await $.command.register({
        name: 'slick-checks',
        description: "List this session's slick tool results; `clear` empties the list",
        argumentHint: '[clear]',
        immediate: true,
      })
    } catch {
      // The name is taken; the tools still serve.
    }
    return next(e)
  })

  on(
    'tool.call',
    {
      tool: [
        'mcp__slick__slick_validate',
        'mcp__slick__slick_check',
        'mcp__slick__slick_search',
        'mcp__slick__aces_layer_check',
        'mcp__slick__aces_closed_config',
        'mcp__slick__aces_rule_templates',
        'mcp__slick__aces_component_gate',
      ],
    },
    async ($, e) => {
      const tool = String(e.tool).replace(/^mcp__slick__/, '') as ToolName
      const { outcome, target } = await serve($, tool, e as unknown as Record<string, unknown>)
      await update($, checks, list => [checkOf(outcome, target), ...list].slice(0, 200))
      return { result: JSON.stringify(outcome, null, 2) }
    },
  ).catch(($, e, next) => ({
    result: JSON.stringify(
      { tool: String(e.tool), status: 'could-not-run', rung: 'none', remedy: 'the slick mod failed: ' + (next.error?.message ?? 'unknown') },
      null,
      2,
    ),
  }))

  on('command.run', { command: 'slick-checks' }, async ($, e) => {
    const arg = e.args.trim()
    if (arg === 'clear') {
      await update($, checks, () => [])
      return { text: "Cleared this session's slick checks." }
    }
    if (arg !== '') return { text: 'Usage: /slick-checks [clear]' }
    const opened = await $.ui.open({ id: PANE, title: 'slick checks' }).catch(() => undefined)
    if (opened?.isPlaced === true) return {}
    // No surface places the pane (a -p run, a headless host): answer as text.
    return { text: formatChecks(await read($, checks)) }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const list = await read($, checks)
    const columns = e.props.bodyColumns
    return (
      <Box flexDirection="column">
        <Text dimColor>tool  target  rung  status  counts (newest first)</Text>
        {list.length === 0 && <Text dimColor>No slick checks have run in this session.</Text>}
        {list.map((c: SlickCheck) => (
          <Text dimColor={c.status === 'clean'}>{rowOf(c, columns)}</Text>
        ))}
      </Box>
    )
  })
}

type Served = { outcome: ToolOutcome; target: string }

/** Run one tool call to its outcome; a refused input is a not-run outcome. */
async function serve($: EngineInterface, tool: ToolName, input: Record<string, unknown>): Promise<Served> {
  const cwd = await $.session.cwd()
  const refuse = (target: string, why: string): Served => ({ outcome: notRun(tool, why), target })

  switch (tool) {
    case 'slick_validate':
    case 'slick_check':
    case 'slick_search': {
      const target = readString(input, tool === 'slick_check' ? 'flow' : tool === 'slick_search' ? 'catalog' : 'file') ?? ''
      const read = readSlickInput(tool, input)
      if ('refuse' in read) return refuse(target, read.refuse)
      const placed = await contain($, cwd, pathsOf(read.input))
      if (typeof placed === 'string') return refuse(target, placed)
      return { outcome: await runSlick($, tool, slickArgs(tool, withPaths(read.input, placed)), cwd), target }
    }
    case 'aces_layer_check': {
      const map = readString(input, 'map')
      const root = readString(input, 'root')
      if (map === undefined) return refuse('', 'give `map`, the layer map JSON')
      const placed = await contain($, cwd, root === undefined ? [map] : [map, root])
      if (typeof placed === 'string') return refuse(map, placed)
      const python = await onPath($, 'python3')
      if (python === undefined) return refuse(map, NO_PYTHON_REMEDY)
      const script = pluginDir($.plugin.root) + '/skills/aces/scripts/layer-check.py'
      const argv = layerCheckArgv(python, script, placed[0] ?? map, placed[1])
      return { outcome: await runChild($, tool, 'python3', argv, cwd, RUN_TIMEOUT_MS), target: map }
    }
    case 'aces_component_gate': {
      const plan = readString(input, 'plan')
      if (plan === undefined) return refuse('', 'give `plan`, the component.plan.json')
      const placed = await contain($, cwd, [plan])
      if (typeof placed === 'string') return refuse(plan, placed)
      const python = await onPath($, 'python3')
      if (python === undefined) return refuse(plan, NO_PYTHON_REMEDY)
      const script = pluginDir($.plugin.root) + '/skills/aces/scripts/component-gate.py'
      const argv = componentGateArgv(python, script, placed[0] ?? plan)
      return { outcome: await runChild($, tool, 'python3', argv, cwd, RUN_TIMEOUT_MS), target: plan }
    }
    case 'aces_closed_config': {
      const root = readString(input, 'root')
      const globs = readStrings(input, 'globs')
      const name = readString(input, 'name')
      if (root === undefined) return refuse('', 'give `root`, the folder to read')
      if (globs === undefined) return refuse(root, '`globs` must be a list of patterns')
      const escaping = globs.find(globEscapes)
      if (escaping !== undefined) return refuse(root, `glob ${escaping} reaches outside root; give one relative to it with no ..`)
      const placed = await contain($, cwd, [root])
      if (typeof placed === 'string') return refuse(root, placed)
      const python = await onPath($, 'python3')
      if (python === undefined) return refuse(root, NO_PYTHON_REMEDY)
      const script = pluginDir($.plugin.root) + '/skills/aces/scripts/closed-config.py'
      const argv = closedConfigArgv(python, script, placed[0] ?? root, globs, name)
      return { outcome: await runChild($, tool, 'python3', argv, cwd, RUN_TIMEOUT_MS), target: root }
    }
    case 'aces_rule_templates': {
      const root = readString(input, 'root')
      const engine = readString(input, 'engine')
      if (root === undefined) return refuse('', 'give `root`, the folder to scan')
      if (engine === undefined || !(ENGINES as readonly string[]).includes(engine)) {
        return refuse(root, 'give `engine`: semgrep (Python templates) or ast-grep (Rust templates)')
      }
      const placed = await contain($, cwd, [root])
      if (typeof placed === 'string') return refuse(root, placed)
      const bin = await onPath($, engine)
      if (bin === undefined) return refuse(root, noEngineRemedy(engine as Engine))
      const templates = pluginDir($.plugin.root) + '/skills/aces/templates'
      const argv =
        engine === 'semgrep'
          ? semgrepArgv(bin, templates + '/semgrep', placed[0] ?? root)
          : astGrepArgv(bin, templates + '/sgconfig.yml', placed[0] ?? root)
      return { outcome: await runTemplates($, engine as Engine, argv, cwd), target: root }
    }
  }
}

/** Run a rule-template engine to its outcome; one that cannot start or times out is could-not-run. */
async function runTemplates($: EngineInterface, engine: Engine, argv: string[], cwd: string): Promise<ToolOutcome> {
  try {
    return templatesOutcome(engine, await $.process.run(argv, { cwd, timeoutMs: RUN_TIMEOUT_MS }))
  } catch (err) {
    return failedToRun('aces_rule_templates', engine, messageOf(err))
  }
}

/**
 * Run slick from an absolute PATH entry, or report not-run. There is no other
 * rung: `cargo run` in the working directory would run its `.cargo/config.toml`
 * runner and `build.rs` with no prompt.
 */
async function runSlick($: EngineInterface, tool: SlickTool, args: string[], cwd: string): Promise<ToolOutcome> {
  const bin = await onPath($, 'slick')
  if (bin === undefined) return notRun(tool, NO_SLICK_REMEDY)
  return runChild($, tool, 'path', slickArgv(bin, args), cwd, RUN_TIMEOUT_MS)
}

/** Run one argv to its outcome; a child that cannot start or times out is could-not-run. */
async function runChild(
  $: EngineInterface,
  tool: ToolName,
  rung: 'path' | 'python3',
  argv: string[],
  cwd: string,
  timeoutMs: number,
): Promise<ToolOutcome> {
  try {
    const run = await $.process.run(argv, { cwd, timeoutMs })
    return outcomeOf(tool, rung, run)
  } catch (err) {
    return failedToRun(tool, rung, messageOf(err))
  }
}

/**
 * The absolute path of `name` in the first absolute PATH entry that holds it.
 * Relative entries are skipped: they would resolve against the session's
 * folder and could run a program the repository planted.
 */
async function onPath($: EngineInterface, name: string): Promise<string | undefined> {
  const path = await $.env.get('PATH')
  for (const dir of (path ?? '').split(':')) {
    if (!dir.startsWith('/')) continue
    const candidate = dir.replace(/\/+$/, '') + '/' + name
    const stat = await $.fs.stat(candidate).catch(() => undefined)
    if (stat?.kind === 'file') return candidate
  }
  return undefined
}

/**
 * The paths made absolute against `cwd`, or why one is refused: each must lie
 * inside the working directory as spelled and with links resolved (a path that
 * does not exist yet is resolved through its folder).
 */
async function contain($: EngineInterface, cwd: string, paths: string[]): Promise<string[] | string> {
  const realCwd = (await $.fs.stat(cwd, { resolve: true }).catch(() => undefined))?.realPath ?? cwd
  const placed: string[] = []
  for (const p of paths) {
    const abs = absolutize(cwd, p)
    const real = await realOf($, abs)
    const inside = isInside(cwd, abs) && (real === undefined || isInside(realCwd, real))
    if (!inside) return `${p} is outside the session's working directory (${cwd}); give a path inside it`
    placed.push(abs)
  }
  return placed
}

/** Where an absolute path lands with links resolved, or undefined when neither it nor its folder stats. */
async function realOf($: EngineInterface, abs: string): Promise<string | undefined> {
  const own = await $.fs.stat(abs, { resolve: true }).catch(() => undefined)
  if (own?.realPath !== undefined) return own.realPath
  const folder = parentOf(abs)
  const dir = await $.fs.stat(folder, { resolve: true }).catch(() => undefined)
  if (dir?.realPath === undefined) return undefined
  return dir.realPath.replace(/\/+$/, '') + '/' + abs.slice(abs.lastIndexOf('/') + 1)
}
