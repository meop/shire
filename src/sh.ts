/**
 * This module contains components for building shell implementations
 * @module
 */

import { readFile } from 'node:fs/promises'

/**
 * Interface defining the contract for shell implementations
 */
export interface Sh {
  /**
   * Name of the shell implementation
   * @example "nu", "pwsh", "zsh"
   */
  name: string

  /**
   * File extension used for shell files
   * @example "nu", "ps1", "zsh"
   */
  extension: string

  /**
   * Builds and returns the complete shell script content
   */
  build(): string

  /**
   * Generates the shell's flags for running a value as a script, without the binary, which the caller prepends
   */
  execArgs(value: string): string

  /**
   * Wraps a script so a ctrl-c ends it quietly, with exit code 130
   */
  quietInterrupt(body: string): string

  /**
   * Loads a file from the shell's directory structure
   */
  fileLoad(
    parts: Array<string>,
    urlResolver?: (specifier: string) => string,
    urlResolverBase?: Array<string>,
  ): Promise<string>
  /**
   * Prints lines using standard output
   */
  print(lines: string | Array<string>): Array<string>
  /**
   * Prints command lines with special formatting
   */
  printCmd(lines: string | Array<string>): Array<string>
  /**
   * Prints error lines with error formatting
   */
  printErr(lines: string | Array<string>): Array<string>
  /**
   * Prints informational lines with info formatting
   */
  printInfo(lines: string | Array<string>): Array<string>
  /**
   * Prints success lines with success formatting
   */
  printSucc(lines: string | Array<string>): Array<string>
  /**
   * Prints warning lines with warning formatting
   */
  printWarn(lines: string | Array<string>): Array<string>

  /**
   * Converts a value to a literal string the shell does not interpolate
   */
  toLiteral: (value: string) => string

  /**
   * Generates trace information
   */
  trace(): string

  /**
   * Sets an environment variable with specified key and value, which every process the script starts inherits
   */
  envSet(key: Array<string>, value: string): string
  /**
   * Sets an environment variable with specified key and a raw string value (applies toLiteral internally)
   */
  envSetStr(key: Array<string>, value: string): string

  /**
   * Sets a variable with specified key and value
   */
  varSet(key: Array<string>, value: string): string
  /**
   * Sets a variable with specified key and a raw string value (applies toLiteral internally)
   */
  varSetStr(key: Array<string>, value: string): string
  /**
   * Sets an array variable with specified key and raw string values (applies toLiteral to each value internally)
   */
  varSetArr(key: Array<string>, values: Array<string>): string
  /**
   * Unsets a variable with specified key
   */
  varUnSet(key: Array<string>): string

  /**
   * Adds lines to the output buffer
   */
  with(lines: string | Array<string>): Sh
}

/**
 * Helper function to format print operations
 */
export function toPrint(
  shell: Sh,
  lines: string | Array<string>,
  op: string,
): Array<string> {
  return (typeof lines === 'string' ? [lines] : lines).map(
    (l) => `${op} ${shell.toLiteral(l)}`,
  )
}

/**
 * Base implementation of the shell interface
 */
export class ShBase implements Sh {
  /**
   * Name of the shell implementation
   */
  name: string

  /**
   * File extension used for shell files
   */
  extension: string

  /**
   * Lines stored in the output buffer
   */
  lines: Array<string | Array<string>> = []

  /**
   * Creates a new ShBase instance
   */
  constructor(name: string, extension: string) {
    this.name = name
    this.extension = extension
  }

  /**
   * Builds and returns the complete shell script content
   */
  build(): string {
    const lines: Array<string> = []
    for (const line of this.lines) {
      lines.push(...(typeof line === 'string' ? [line] : line))
      lines.push('')
    }
    return lines.join('\n')
  }

  /**
   * Abstract method for generating the shell's invocation flags
   */
  execArgs(_value: string): string {
    throw new Error('abstract')
  }

  /**
   * Returns the script unchanged: a shell stops quietly on a ctrl-c unless it says otherwise
   */
  quietInterrupt(body: string): string {
    return body
  }

  /**
   * Loads a file from the shell's directory structure
   */
  async fileLoad(
    parts: Array<string>,
    urlResolver?: (specifier: string) => string,
    urlResolverBase?: Array<string>,
  ): Promise<string> {
    let _path = [...(urlResolverBase ?? ['.']), 'sh', this.name, ...parts]
      .join(
        '/',
      )
    if (!_path.endsWith(`.${this.extension}`)) {
      _path = `${_path}.${this.extension}`
    }
    const fetchUrl = new URL(urlResolver ? urlResolver(_path) : import.meta.resolve(_path))
    try {
      if (fetchUrl.protocol === 'file:') {
        return await readFile(fetchUrl, 'utf-8')
      }
      const res = await fetch(fetchUrl)
      if (res.ok) {
        return await res.text()
      }
    } catch (e) {
      if ((e as { code?: string }).code === 'ENOENT' || e instanceof TypeError) {
        return ''
      }
      throw e
    }
    return ''
  }

  /**
   * Prints lines using standard output
   */
  print(lines: string | Array<string>): Array<string> {
    return toPrint(this, lines, 'opPrint')
  }

  /**
   * Prints command lines with special formatting
   */
  printCmd(lines: string | Array<string>): Array<string> {
    return toPrint(this, lines, 'opPrintCmd')
  }

  /**
   * Prints error lines with error formatting
   */
  printErr(lines: string | Array<string>): Array<string> {
    return toPrint(this, lines, 'opPrintErr')
  }

  /**
   * Prints informational lines with info formatting
   */
  printInfo(lines: string | Array<string>): Array<string> {
    return toPrint(this, lines, 'opPrintInfo')
  }

  /**
   * Prints success lines with success formatting
   */
  printSucc(lines: string | Array<string>): Array<string> {
    return toPrint(this, lines, 'opPrintSucc')
  }

  /**
   * Prints warning lines with warning formatting
   */
  printWarn(lines: string | Array<string>): Array<string> {
    return toPrint(this, lines, 'opPrintWarn')
  }

  /**
   * Converts a value to a literal string safe for use in shell code
   */
  toLiteral(_value: string): string {
    throw new Error('abstract')
  }

  /**
   * Generates trace information
   */
  trace(): string {
    throw new Error('abstract')
  }

  /**
   * Sets an environment variable with specified key and value
   */
  envSet(_key: Array<string>, _value: string): string {
    throw new Error('abstract')
  }

  /**
   * Sets an environment variable with specified key and a raw string value (applies toLiteral internally)
   */
  envSetStr(key: Array<string>, value: string): string {
    return this.envSet(key, this.toLiteral(value))
  }

  /**
   * Sets a variable with specified key and value
   */
  varSet(_key: Array<string>, _value: string): string {
    throw new Error('abstract')
  }

  /**
   * Sets a variable with specified key and a raw string value (applies toLiteral internally)
   */
  varSetStr(key: Array<string>, value: string): string {
    return this.varSet(key, this.toLiteral(value))
  }

  /**
   * Sets an array variable with specified key and values
   */
  varSetArr(_key: Array<string>, _values: Array<string>): string {
    throw new Error('abstract')
  }

  /**
   * Unsets a variable with specified key
   */
  varUnSet(_key: Array<string>): string {
    throw new Error('abstract')
  }

  /**
   * Adds lines to the output buffer
   */
  with(lines: string | Array<string>): this {
    this.lines.push(lines)
    return this
  }
}
