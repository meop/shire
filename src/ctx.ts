/**
 * This module contains components for building context implementations
 * @module
 */

/**
 * Context interface containing request and system information
 */
export type Ctx = {
  /**
   * Original request URL
   */
  req_orig: string
  /**
   * Request path
   */
  req_path: string
  /**
   * Request search parameters
   */
  req_srch: string
  /**
   * System CPU architecture
   */
  sys_cpu_arch?: string
  /**
   * System CPU vendor
   */
  sys_cpu_vend?: string
  /**
   * System host name
   */
  sys_host?: string
  /**
   * System OS desktop environment
   */
  sys_os_de?: string
  sys_gpu?: string
  /**
   * System OS
   */
  sys_os?: string
  /**
   * System OS like
   */
  sys_os_like?: string
  /**
   * System OS platform
   */
  sys_os_plat?: string
  /**
   * System OS version
   */
  sys_os_vers?: string
  /**
   * System OS version code
   */
  sys_os_vers_code?: string
  /**
   * System user name
   */
  sys_user?: string
}

/**
 * Gets a search parameter value from URLSearchParams
 */
function getSp(usp: URLSearchParams, key: string): string | undefined {
  return usp.has(key) ? (usp.get(key) ?? '') : undefined
}

/**
 * Creates a context object from a request
 */
export function getCtx(request: Request): Ctx {
  const url = new URL(
    request.url.endsWith('/') ? request.url.slice(0, -1) : request.url,
  )
  const usp = new URLSearchParams(url.search)
  const spSysCpuArch = getSp(usp, 'sysCpuArch')
  const spSysCpuVend = getSp(usp, 'sysCpuVend')
  const spSysHost = getSp(usp, 'sysHost')
  const spSysOsDe = getSp(usp, 'sysOsDe')
  const spSysGpu = getSp(usp, 'sysGpu')
  const spSysOs = getSp(usp, 'sysOs')
  const spSysOsLike = getSp(usp, 'sysOsLike')
  const spSysOsPlat = getSp(usp, 'sysOsPlat')
  const spSysOsVers = getSp(usp, 'sysOsVers')
  const spSysOsVersCode = getSp(usp, 'sysOsVersCode')
  const spSysUser = getSp(usp, 'sysUser')

  return {
    sys_cpu_arch: spSysCpuArch,
    sys_cpu_vend: spSysCpuVend,
    sys_host: spSysHost,
    req_orig: url.origin,
    sys_os_de: spSysOsDe,
    sys_gpu: spSysGpu,
    sys_os: spSysOs,
    sys_os_like: spSysOsLike,
    sys_os_plat: spSysOsPlat,
    sys_os_vers: spSysOsVers,
    sys_os_vers_code: spSysOsVersCode,
    req_path: url.pathname,
    req_srch: url.search,
    sys_user: spSysUser,
  }
}

/**
 * Replaces placeholders in a line with context values
 */
export function withCtx(line: string, context: Ctx): string {
  let l = line
  if (l.includes('{')) {
    const items = Object.keys(context).map(
      (key) => [key, context[key as keyof typeof context] ?? ''],
    )
    for (const item of items) {
      l = l.replaceAll(`{${item[0].toUpperCase()}}`, item[1])
    }
  }
  return l
}
