/**
 * This module contains components for building register implementations
 * @module
 */

const KEY_SPLIT = '_'
const VAL_SPLIT = '|'

/**
 * Splits a key string into parts using the key split delimiter
 */
export function splitKey(key: string | undefined): Array<string> {
  return key?.split(KEY_SPLIT)?.map((k) => k.toLowerCase()) ?? []
}

/**
 * Joins key parts into a single string using the key split delimiter
 */
export function joinKey(...parts: Array<string>): string {
  return parts.join(KEY_SPLIT).toUpperCase()
}

/**
 * Splits a value string into parts using the value split delimiter
 */
export function splitVal(value: string | undefined): Array<string> {
  return value?.split(VAL_SPLIT) ?? []
}

/**
 * Joins value parts into a single string using the value split delimiter
 */
export function joinVal(...parts: Array<string>): string {
  return parts.join(VAL_SPLIT)
}
