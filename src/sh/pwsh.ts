import { joinKey } from '../reg.ts'
import { type Sh, ShBase } from '../sh.ts'

/**
 * This module contains components for building PowerSh shell implementations
 * @module
 */

/**
 * PowerSh implementation of the Sh interface
 */
export class PowerSh extends ShBase implements Sh {
  /**
   * Creates a new instance of PowerSh.
   */
  constructor() {
    super('pwsh', 'ps1')
  }

  /**
   * Generates the invocation flags for running a value as a PowerSh script
   */
  override execArgs(value: string): string {
    return `-noprofile -c ${value}`
  }

  /**
   * Converts a value to a literal string for PowerSh
   */
  override toLiteral(value: string): string {
    return `'${value.replaceAll("'", "''")}'`
  }

  /**
   * Returns the trace command for PowerSh
   */
  override trace(): string {
    return 'Set-PSDebug -Trace 1'
  }

  /**
   * Sets an environment variable in the PowerSh environment
   */
  override envSet(key: Array<string>, value: string): string {
    return `$env:${joinKey(...key)} = ${value}`
  }

  /**
   * Sets a variable in the PowerSh environment
   */
  override varSet(key: Array<string>, value: string): string {
    return `$${joinKey(...key)} = ${value}`
  }

  /**
   * Sets an array variable in the PowerSh environment (applies toLiteral to each value)
   */
  override varSetArr(key: Array<string>, values: Array<string>): string {
    return `$${joinKey(...key)} = @( ${values.map((v) => this.toLiteral(v ?? '')).join(', ')} )`
  }

  /**
   * Unsets a variable from the PowerSh environment
   */
  override varUnSet(key: Array<string>): string {
    return `Remove-Variable ${joinKey(...key)} -ErrorAction SilentlyContinue`
  }
}
