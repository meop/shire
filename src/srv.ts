import { type Cmd, CmdBase } from './cmd.ts'
import { Fmt } from './serde.ts'

/**
 * This module contains components for building server implementations
 * @module
 */

/**
 * A server command with the standard server options and switches
 */
export class SrvBase extends CmdBase implements Cmd {
  /**
   * Creates a new SrvBase instance
   */
  constructor(scopes: Array<string>) {
    super(scopes)
    this.options = [
      {
        keys: ['-f', '--format'],
        description: `shell print format [${Object.keys(Fmt).map((k, i) => !i ? k : `[${k}]`).join(', ')}]`,
      },
    ]
    this.switches = [
      { keys: ['-d', '--debug'], description: 'shell print debug' },
      { keys: ['-g', '--grayscale'], description: 'shell print skip color' },
      { keys: ['-h', '--help'], description: 'shell print help' },
      { keys: ['-l', '--log'], description: 'server print log' },
      { keys: ['-n', '--dry-run'], description: 'shell run skip' },
      { keys: ['-t', '--trace'], description: 'shell print trace' },
      { keys: ['-v', '--verbose'], description: 'shell print verbose' },
      { keys: ['-y', '--yes'], description: 'shell run skip prompt' },
    ]
  }
}
