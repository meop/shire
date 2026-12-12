import { joinKey } from '../reg.ts'
import { type Sh, ShBase } from '../sh.ts'

/**
 * This module contains components for building ZSh shell implementations
 * @module
 */

/**
 * ZSh implementation of the Sh interface
 */
export class ZSh extends ShBase implements Sh {
  /**
   * Creates a new instance of ZSh.
   */
  constructor() {
    super('zsh', 'zsh')
  }

  /**
   * Generates the invocation flags for running a value as a ZSh script
   */
  override execArgs(value: string): string {
    return `--no-rcs -c ${value}`
  }

  /**
   * Converts a value to a literal string for ZSh
   * @returns Single-quoted string with escaped quotes; zsh reads everything else in single quotes as it is
   */
  override toLiteral(value: string): string {
    return `'${value.replaceAll("'", "'\\''")}'`
  }

  /**
   * Returns the trace command for ZSh.
   */
  override trace(): string {
    return 'set -x'
  }

  /**
   * Sets an environment variable in the ZSh environment
   */
  override envSet(key: Array<string>, value: string): string {
    return `export ${joinKey(...key)}=${value}`
  }

  /**
   * Sets a variable in the ZSh environment
   */
  override varSet(key: Array<string>, value: string): string {
    return `${joinKey(...key)}=${value}`
  }

  /**
   * Sets an array variable in the ZSh environment (applies toLiteral to each value)
   */
  override varSetArr(key: Array<string>, values: Array<string>): string {
    return `${joinKey(...key)}=( ${values.map((v) => this.toLiteral(v ?? '')).join(' ')} )`
  }

  /**
   * Unsets a variable from the ZSh environment
   */
  override varUnSet(key: Array<string>): string {
    return `unset ${joinKey(...key)}`
  }
}
