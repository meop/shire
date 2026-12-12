import { joinKey } from '../reg.ts'
import { type Sh, ShBase } from '../sh.ts'

/**
 * This module contains components for building NuSh shell implementations
 * @module
 */

// the outer catch takes a ctrl-c that lands during the inner one.
// the condition is op.nu's opInterrupted; see AGENTS.md (Ctrl-C)
const QUIET_INTERRUPT_STOP = [
  `if ($e.debug | str starts-with 'Interrupted ') or ($e.details.code? == 'nu::shell::io::interrupted') or ($e.exit_code? in [130, -2, -1073741510]) {`,
  '  exit 130',
  '}',
  '$e.raw',
]
const QUIET_INTERRUPT_HEAD = ['try {', 'try {']
const QUIET_INTERRUPT_TAIL = [
  '} catch { |e|',
  ...QUIET_INTERRUPT_STOP.map((l) => `  ${l}`),
  '}',
  '} catch { |e|',
  ...QUIET_INTERRUPT_STOP.map((l) => `  ${l}`),
  '}',
]

/**
 * NuSh implementation of the Sh interface
 */
export class NuSh extends ShBase implements Sh {
  /**
   * Creates a new instance of NuSh.
   */
  constructor() {
    super('nu', 'nu')
  }

  /**
   * Generates the invocation flags for running a value as a NuSh script
   */
  override execArgs(value: string): string {
    return `--no-config-file -c ${value}`
  }

  /**
   * Builds the script, wrapped so a ctrl-c ends it quietly with 130
   */
  override build(): string {
    return this.quietInterrupt(super.build())
  }

  /**
   * Wraps a NuSh script so a ctrl-c ends it quietly with exit code 130; any other error is raised again
   */
  override quietInterrupt(body: string): string {
    return [...QUIET_INTERRUPT_HEAD, body, ...QUIET_INTERRUPT_TAIL].join('\n')
  }

  /**
   * Converts a value to a literal string for NuSh using adaptive raw string depth
   * @returns Raw string literal with sufficient hash depth to avoid conflicts
   */
  override toLiteral(value: string): string {
    // nu's raw string parser misreads r#'#... as an unclosed delimiter when the leading run of '#'
    // in the content is at least as long as the opening depth, so the depth must clear that run too
    const leadingHashes = value.match(/^#*/)?.[0].length ?? 0
    let depth = 1
    while (value.includes(`'${'#'.repeat(depth)}`) || depth <= leadingHashes) {
      depth++
    }
    const hash = '#'.repeat(depth)
    return `r${hash}'${value}'${hash}`
  }

  /**
   * Returns the trace command for NuSh (empty as there's no direct equivalent)
   */
  override trace(): string {
    return ''
  }

  /**
   * Sets an environment variable in the NuSh environment
   */
  override envSet(key: Array<string>, value: string): string {
    return `$env.${joinKey(...key)} = ${value}`
  }

  /**
   * Sets a variable in the NuSh environment
   */
  override varSet(key: Array<string>, value: string): string {
    return `$env.${joinKey(...key)} = ${value}`
  }

  /**
   * Sets an array variable in the NuSh environment (applies toLiteral to each value)
   */
  override varSetArr(key: Array<string>, values: Array<string>): string {
    return `$env.${joinKey(...key)} = [ ${values.map((v) => this.toLiteral(v ?? '')).join(', ')} ]`
  }

  /**
   * Unsets a variable from the NuSh environment
   */
  override varUnSet(key: Array<string>): string {
    return `hide-env ${joinKey(...key)}`
  }
}
