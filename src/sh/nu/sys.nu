$env.SYS_CPU_ARCH = match (uname | get machine | str lowercase) {
  arm64 => 'aarch64',
  amd64 => 'x86_64',
  $x => $x,
}
$env.REQ_URL_SH = $"($env.REQ_URL_SH)?sysCpuArch=($env.SYS_CPU_ARCH)"

# the cpu's maker, by vendor, which a vm's cpu has though its brand is blank
let _raw_vend = sys cpu | first | get -o vendor_id | default '' | str lowercase
$env.SYS_CPU_VEND = match $_raw_vend {
  $x if ($x | str starts-with authenticamd) or ($x | str starts-with amd) => 'amd',
  $x if ($x | str starts-with genuineintel) or ($x | str starts-with intel) => 'intel',
  $x if ($x | str starts-with apple) => 'apple',
  $x if ($x | is-not-empty) and $env.SYS_CPU_ARCH == aarch64 => 'arm',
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

    if SYS_OS not-in $env and ($env.ID? | is-not-empty) {
      $env.SYS_OS = $env.ID | str lowercase
      $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOs=($env.SYS_OS)"
    }

    if SYS_OS_LIKE not-in $env and SYS_OS in $env {
      $env.SYS_OS_LIKE = if ($env.ID_LIKE? | is-not-empty) { $"($env.SYS_OS)_($env.ID_LIKE | str lowercase)" } else { $env.SYS_OS } | str replace --all ' ' '_'
      $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOsLike=($env.SYS_OS_LIKE)"
    }

    if SYS_OS_VERS not-in $env and ($env.VERSION_ID? | is-not-empty) {
      $env.SYS_OS_VERS = $env.VERSION_ID | str lowercase
      $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOsVers=($env.SYS_OS_VERS)"
    }

    if SYS_OS_VERS_CODE not-in $env and ($env.VERSION_CODENAME? | is-not-empty) {
      $env.SYS_OS_VERS_CODE = $env.VERSION_CODENAME | str lowercase
      $env.REQ_URL_SH = $"($env.REQ_URL_SH)&sysOsVersCode=($env.SYS_OS_VERS_CODE)"
    }
  }
}

# every gpu maker here, as sys_os_like lists its distros, primary or not and with a driver yet or not: windows lists its
# present display adapters, each by its pci vendor or its acpi id; on linux each pci display device but one passed to a
# vm (vfio-pci, pci-stub), which is the vm's, and a soc's gpu by its driver, as it is not on pci. a vm's own gpu is
# named for what it is, virtio, vmware or qemu, as that is all the vm sees
if SYS_GPU not-in $env {
  let driver = { |dev| try { ls --long --directory $"($dev)/driver" | get 0.target | path basename } catch { '' } }
  let gpus = match $env.SYS_OS_PLAT {
    linux => (
      (
        glob '/sys/bus/pci/devices/*'
          | where { |d| (open --raw $"($d)/class" | str trim | str starts-with '0x03') and (do $driver $d) not-in ['vfio-pci' 'pci-stub'] }
          | each { |d|
            match (open --raw $"($d)/vendor" | str trim) {
              '0x10de' => 'nvidia',
              '0x1002' => 'amd',
              '0x8086' => 'intel',
              '0x1af4' => 'virtio',
              '0x15ad' => 'vmware',
              '0x1234' | '0x1b36' => 'qemu',
              _ => null,
            }
          }
      ) ++ (
        glob '/sys/class/drm/card*' | where { |c| ($c | path basename) =~ '^card\d+$' }
          | each { |c|
            match (do $driver $"($c)/device") {
              $d if ($d | str starts-with msm) or $d == adreno => 'qualcomm',
              asahi => 'apple',
              _ => null,
            }
          }
      )
    ),
    windows => (
      ^pwsh -NoLogo -NoProfile -Command '(Get-CimInstance Win32_VideoController).PNPDeviceID' | complete | get stdout | lines
        | each { |id|
          if ($id =~ 'VEN_10DE') { 'nvidia' } else if ($id =~ 'VEN_1002') { 'amd' } else if ($id =~ 'VEN_8086') {
            'intel'
          } else if ($id =~ 'VEN_QCOM') { 'qualcomm' } else if ($id =~ 'VEN_1AF4') { 'virtio' } else if ($id =~ 'VEN_15AD') {
            'vmware'
          } else if ($id =~ 'VEN_1234|VEN_1B36') { 'qemu' }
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
