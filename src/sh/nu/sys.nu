$env.SYS_CPU_ARCH = match (uname | get machine | str lowercase) {
  arm64 => 'aarch64',
  amd64 => 'x86_64',
  $x => $x,
}
$env.REQ_URL_SH = $"($env.REQ_URL_SH)?sysCpuArch=($env.SYS_CPU_ARCH)"

let _raw_vend = sys cpu | first | get name | str lowercase
$env.SYS_CPU_VEND = match $_raw_vend {
  $x if ($x | str starts-with amd) => 'amd',
  $x if ($x | str starts-with apple) => 'apple',
  $x if ($x | str starts-with arm) => 'arm',
  $x if ($x | str starts-with intel) => 'intel',
}
if $env.SYS_CPU_VEND != null {
  $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysCpuVend=($env.SYS_CPU_VEND)"
}

$env.SYS_HOST = sys host | get hostname | str lowercase
$env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysHost=($env.SYS_HOST)"

$env.SYS_OS_PLAT = match (uname | get kernel-name | str lowercase) {
  darwin => 'darwin',
  linux => 'linux',
  windows_nt => 'windows',
  $x => $x,
}
$env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOsPlat=($env.SYS_OS_PLAT)"

if $env.SYS_OS_PLAT == linux {
  if SYS_OS_DE not-in $env and XDG_SESSION_DESKTOP in $env {
    $env.SYS_OS_DE = match ($env.XDG_SESSION_DESKTOP | str lowercase) {
      kde => 'plasma',
      rpd | rpd-labwc => 'lxde',
      $x => $x,
    }
    $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOsDe=($env.SYS_OS_DE)"
  }

  if ('/etc/os-release' | path exists) {
    open /etc/os-release
      | lines
      | parse '{key}={value}'
      | update value { |v| str trim --char '"' }
      | transpose --as-record --header-row
      | load-env

    if SYS_OS not-in $env and ID in $env {
      $env.SYS_OS = $env.ID | str lowercase
      $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOs=($env.SYS_OS)"
    }

    if SYS_OS_LIKE not-in $env and SYS_OS in $env {
      $env.SYS_OS_LIKE = if ID_LIKE in $env { $"($env.SYS_OS)_($env.ID_LIKE | str lowercase)" } else { $env.SYS_OS } | str replace --all ' ' '_'
      $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOsLike=($env.SYS_OS_LIKE)"
    }

    if SYS_OS_VERS not-in $env and VERSION_ID in $env {
      $env.SYS_OS_VERS = $env.VERSION_ID | str lowercase
      $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOsVers=($env.SYS_OS_VERS)"
    }

    if SYS_OS_VERS_CODE not-in $env and VERSION_CODENAME in $env {
      $env.SYS_OS_VERS_CODE = $env.VERSION_CODENAME | str lowercase
      $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOsVersCode=($env.SYS_OS_VERS_CODE)"
    }
  }
}

# every gpu maker here, as sys_os_like lists its distros: windows lists its present display adapters, each by its pci
# vendor or its acpi id; a linux gpu is one a graphics driver holds, so one passed to a vm through vfio is not this
# host's; a virtual one names no maker
if SYS_GPU not-in $env {
  let gpus = match $env.SYS_OS_PLAT {
    linux => (
      glob '/sys/class/drm/card*' | where { |c| ($c | path basename) =~ '^card\d+$' }
        | each { |c| try { ls --long --directory $"($c)/device/driver" | get 0.target | path basename } catch { '' } }
        | each { |d|
          match $d {
            amdgpu | radeon => 'amd',
            i915 | xe => 'intel',
            nvidia | nouveau => 'nvidia',
            msm => 'qualcomm',
            asahi => 'apple',
            _ => null,
          }
        }
    ),
    windows => (
      ^pwsh -NoLogo -NoProfile -Command '(Get-CimInstance Win32_VideoController).PNPDeviceID' | complete | get stdout | lines
        | each { |id|
          if ($id =~ 'VEN_10DE') { 'nvidia' } else if ($id =~ 'VEN_1002') { 'amd' } else if ($id =~ 'VEN_8086') {
            'intel'
          } else if ($id =~ 'QCOM') { 'qualcomm' }
        }
    ),
    darwin => (if $env.SYS_CPU_ARCH == aarch64 { ['apple'] } else { [] }),
    _ => [],
  } | compact | uniq | sort
  if ($gpus | is-not-empty) {
    $env.SYS_GPU = $gpus | str join '_'
    $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysGpu=($env.SYS_GPU)"
  }
}

$env.SYS_USER = whoami | str lowercase
$env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysUser=($env.SYS_USER)"
