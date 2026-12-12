/**
 * This module contains components for building environment implementations
 * @module
 */

import { joinKey, joinVal, splitVal } from './reg.ts'

/**
 * Interface defining the contract for environment configuration management
 */
export interface Env {
  /**
   * Store containing key-value pairs for environment variables
   */
  store: Record<string, string | undefined>
  /**
   * Gets a value from the environment store using a key path
   */
  get(key: Array<string>): string | undefined
  /**
   * Gets a split value from the environment store using a key path
   */
  getSplit(key: Array<string>): Array<string>
  /**
   * Sets a value in the environment store using a key path
   */
  set(key: Array<string>, value: string): void
  /**
   * Appends a value to an existing value in the environment store using a key path
   */
  setAppend(key: Array<string>, value: string): void
}

/**
 * Base implementation of the Env interface
 */
export class EnvBase implements Env {
  /**
   * Store containing key-value pairs for environment variables
   */
  store: Record<string, string | undefined> = {}

  /**
   * Gets a value from the environment store using a key path
   */
  get(key: Array<string>): string | undefined {
    return this.store[joinKey(...key)]
  }

  /**
   * Gets a split value from the environment store using a key path
   */
  getSplit(key: Array<string>): Array<string> {
    return splitVal(this.get(key))
  }

  /**
   * Sets a value in the environment store using a key path
   */
  set(key: Array<string>, value: string): void {
    this.store[joinKey(...key)] = value
  }

  /**
   * Appends a value to an existing value in the environment store using a key path
   */
  setAppend(key: Array<string>, value: string): void {
    if (this.store[joinKey(...key)]) {
      this.set(key, joinVal(...this.getSplit(key), value))
    } else {
      this.set(key, value)
    }
  }
}
