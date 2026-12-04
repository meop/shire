if ($IsWindows) {
  $_raw_arch = "${env:PROCESSOR_ARCHITECTURE}".ToLower()
} else {
  $_raw_arch = "$(uname -m)".ToLower()
}
$env:SYS_CPU_ARCH = switch ($_raw_arch) {
  arm64 { 'aarch64' }
  amd64 { 'x86_64' }
  default { $_raw_arch }
}
$env:REQ_URL_SH = "${env:REQ_URL_SH}?sysCpuArch=${env:SYS_CPU_ARCH}"

# windows names its cpu's maker in the environment, as AuthenticAMD, GenuineIntel or ARMv8
if ($IsWindows) {
  $_raw_vend = switch -Wildcard ("${env:PROCESSOR_IDENTIFIER}".ToLower()) {
    *authenticamd { 'amd' }
    *genuineintel { 'intel' }
    armv* { 'arm' }
  }
} elseif ($IsLinux) {
  # by vendor, which a vm's cpu has though its model name is blank
  $_raw_vend = "$(lscpu | grep '^Vendor ID:' | cut -d ':' -f 2 | xargs)".ToLower()
} else {
  $_raw_vend = "$(sysctl machdep.cpu.brand_string 2> /dev/null | cut -d ':' -f 2 | xargs)".ToLower()
}
$env:SYS_CPU_VEND = switch -Wildcard ($_raw_vend) {
  authenticamd* { 'amd'; break }
  amd* { 'amd'; break }
  genuineintel* { 'intel'; break }
  intel* { 'intel'; break }
  apple* { 'apple'; break }
  arm* { 'arm'; break }
  ?* { if ($env:SYS_CPU_ARCH -eq 'aarch64') { 'arm' }; break }
}
if ($env:SYS_CPU_VEND) {
  $env:REQ_URL_SH = "${env:REQ_URL_SH}&sysCpuVend=${env:SYS_CPU_VEND}"
}

if ($IsWindows) {
  $env:SYS_HOST = "${env:COMPUTERNAME}".ToLower()
} else {
  $env:SYS_HOST = "$(hostname)".ToLower()
}
$env:REQ_URL_SH = "${env:REQ_URL_SH}&sysHost=${env:SYS_HOST}"

$env:SYS_OS_PLAT = if ($IsMacOS) { 'darwin' } elseif ($IsLinux) { 'linux' } elseif ($IsWindows) { 'windows' } else { 'unknown' }
$env:REQ_URL_SH = "${env:REQ_URL_SH}&sysOsPlat=${env:SYS_OS_PLAT}"

if ($env:SYS_OS_PLAT -eq 'linux') {
  if (-not $env:SYS_OS_DE -and $env:XDG_SESSION_DESKTOP) {
    $_de = "${env:XDG_SESSION_DESKTOP}".ToLower()
    $env:SYS_OS_DE = switch ($_de) {
      kde { 'plasma' }
      rpd { 'lxde' }
      rpd-labwc { 'lxde' }
      default { $_de }
    }
    $env:REQ_URL_SH = "${env:REQ_URL_SH}&sysOsDe=${env:SYS_OS_DE}"
  }

  if (Test-Path /etc/os-release) {
    (Get-Content -Path /etc/os-release -Raw | ConvertFrom-StringData).GetEnumerator()
    | ForEach-Object {
      Set-Variable -Name "$($_.Name)" -Value "$($_.Value)".Trim('"')
    }

    if (-not $env:SYS_OS -and $ID) {
      $env:SYS_OS = "${ID}".ToLower()
      $env:REQ_URL_SH = "${env:REQ_URL_SH}&sysOs=${env:SYS_OS}"
    }

    if (-not $env:SYS_OS_LIKE -and $env:SYS_OS) {
      $env:SYS_OS_LIKE = "$(if ($ID_LIKE) { "${env:SYS_OS}_${ID_LIKE}" } else { "${env:SYS_OS}" })".ToLower().Replace(' ', '_')
      $env:REQ_URL_SH = "${env:REQ_URL_SH}&sysOsLike=${env:SYS_OS_LIKE}"
    }

    if (-not $env:SYS_OS_VERS -and $VERSION_ID) {
      $env:SYS_OS_VERS = "${VERSION_ID}".ToLower()
      $env:REQ_URL_SH = "${env:REQ_URL_SH}&sysOsVers=${env:SYS_OS_VERS}"
    }

    if (-not $env:SYS_OS_VERS_CODE -and $VERSION_CODENAME) {
      $env:SYS_OS_VERS_CODE = "${VERSION_CODENAME}".ToLower()
      $env:REQ_URL_SH = "${env:REQ_URL_SH}&sysOsVersCode=${env:SYS_OS_VERS_CODE}"
    }
  }
}

# every gpu maker here, as sys_os_like lists its distros, primary or not and with a driver yet or not: windows lists its
# present display adapters, each by its pci vendor or its acpi id; on linux each pci display device but one passed to a
# vm (vfio-pci, pci-stub), which is the vm's, and a soc's gpu by its driver, as it is not on pci. a vm's own gpu is
# named for what it is, virtio, vmware or qemu, as that is all the vm sees
if (-not $env:SYS_GPU) {
  $_gpus = if ($IsWindows) {
    (Get-CimInstance Win32_VideoController -ErrorAction Ignore).PNPDeviceID | ForEach-Object {
      switch -Wildcard ($_) {
        *VEN_10DE* { 'nvidia' }
        *VEN_1002* { 'amd' }
        *VEN_8086* { 'intel' }
        *VEN_QCOM* { 'qualcomm' }
        *VEN_1AF4* { 'virtio' }
        *VEN_15AD* { 'vmware' }
        *VEN_1234* { 'qemu' }
        *VEN_1B36* { 'qemu' }
      }
    }
  } elseif ($IsLinux) {
    Get-ChildItem /sys/bus/pci/devices -ErrorAction Ignore | Where-Object {
      (Get-Content "$($_.FullName)/class" -ErrorAction Ignore) -like '0x03*' -and
      ((Get-Item "$($_.FullName)/driver" -ErrorAction Ignore).LinkTarget | Split-Path -Leaf) -notin 'vfio-pci', 'pci-stub'
    } | ForEach-Object {
      switch (Get-Content "$($_.FullName)/vendor") {
        '0x10de' { 'nvidia' }
        '0x1002' { 'amd' }
        '0x8086' { 'intel' }
        '0x1af4' { 'virtio' }
        '0x15ad' { 'vmware' }
        '0x1234' { 'qemu' }
        '0x1b36' { 'qemu' }
      }
    }
    Get-ChildItem /sys/class/drm -Filter 'card*' -ErrorAction Ignore | Where-Object { $_.Name -match '^card\d+$' } | ForEach-Object {
      switch ((Get-Item "$($_.FullName)/device/driver" -ErrorAction Ignore).LinkTarget | Split-Path -Leaf) {
        { $_ -like 'msm*' -or $_ -eq 'adreno' } { 'qualcomm' }
        asahi { 'apple' }
      }
    }
  } elseif ($IsMacOS -and $env:SYS_CPU_ARCH -eq 'aarch64') {
    'apple'
  }
  if ($_gpus) {
    $env:SYS_GPU = ($_gpus | Sort-Object -Unique) -join '_'
    $env:REQ_URL_SH = "${env:REQ_URL_SH}&sysGpu=${env:SYS_GPU}"
  }
}

if ($IsWindows) {
  $env:SYS_USER = "${env:USERNAME}".ToLower()
} else {
  $env:SYS_USER = "$(whoami)".ToLower()
}
$env:REQ_URL_SH = "${env:REQ_URL_SH}&sysUser=${env:SYS_USER}"
