// The slick mod's state contract: the values it keeps in `$.state` for the
// session. `claude plugin validate` holds every `$.state` key the module names
// to this file (found at types/index.d.ts by default from Claude Code 2.1.299,
// so plugin.json carries no `types` field).

/** One check a slick tool ran (or declined to run), as the /slick-checks list shows it. */
export type SlickCheck = {
  /** The tool's short name, e.g. `slick_validate`. */
  tool: string
  /** What it checked: the file, files, map or root, as given. */
  target: string
  /** Which runner ran: `path`, `python3`, `semgrep`, `ast-grep`, or `none`. */
  rung: string
  /** `clean`, `findings`, `could-not-run`, or `not-run`. */
  status: string
  /** A short count of what the report holds, e.g. `2 problems`. */
  counts: string
}

declare module 'claude-code' {
  interface PluginState {
    slick: {
      /** This session's checks, newest first. */
      checks: SlickCheck[]
    }
  }
}
