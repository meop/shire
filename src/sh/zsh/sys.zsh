_raw_arch="${(L)$(uname -m)}"
case "$_raw_arch" in
  arm64) export SYS_CPU_ARCH='aarch64' ;;
  amd64) export SYS_CPU_ARCH='x86_64' ;;
  *) export SYS_CPU_ARCH="$_raw_arch" ;;
esac
export REQ_URL_SH="${REQ_URL_SH}?sysCpuArch=${SYS_CPU_ARCH}"

# the cpu's maker: linux names it by vendor, which a vm's cpu has though its model name is blank, and macos by brand
if type lscpu > /dev/null; then
  _raw_vend="${(L)$(lscpu | grep '^Vendor ID:' | cut -d ':' -f 2 | xargs)}"
elif type sysctl > /dev/null; then
  _raw_vend="${(L)$(sysctl machdep.cpu.brand_string 2> /dev/null | cut -d ':' -f 2 | xargs)}"
fi
case "$_raw_vend" in
  authenticamd*|amd*) export SYS_CPU_VEND='amd' ;;
  genuineintel*|intel*) export SYS_CPU_VEND='intel' ;;
  apple*) export SYS_CPU_VEND='apple' ;;
  ?*) [[ $SYS_CPU_ARCH == aarch64 ]] && export SYS_CPU_VEND='arm' ;;
esac
if [[ $SYS_CPU_VEND ]]; then
  export REQ_URL_SH="${REQ_URL_SH}&sysCpuVend=${SYS_CPU_VEND}"
fi

export SYS_HOST="${(L)$(hostname)}"
export REQ_URL_SH="${REQ_URL_SH}&sysHost=${SYS_HOST}"

_raw_plat="${(L)$(uname)}"
case "$_raw_plat" in
  darwin) export SYS_OS_PLAT='darwin' ;;
  linux) export SYS_OS_PLAT='linux' ;;
  *) export SYS_OS_PLAT="$_raw_plat" ;;
esac
export REQ_URL_SH="${REQ_URL_SH}&sysOsPlat=${SYS_OS_PLAT}"

if [[ $SYS_OS_PLAT == linux ]]; then
  if [[ -z $SYS_OS_DE ]] && [[ $XDG_SESSION_DESKTOP ]]; then
    _raw_de="${(L)XDG_SESSION_DESKTOP}"
    case "$_raw_de" in
      kde) export SYS_OS_DE='plasma' ;;
      rpd|rpd-labwc) export SYS_OS_DE='lxde' ;;
      *) export SYS_OS_DE="$_raw_de" ;;
    esac
    export REQ_URL_SH="${REQ_URL_SH}&sysOsDe=${SYS_OS_DE}"
  fi

  if [[ -f /etc/os-release ]]; then
    source /etc/os-release

    if [[ -z $SYS_OS ]] && [[ $ID ]]; then
      export SYS_OS="${(L)ID}"
      export REQ_URL_SH="${REQ_URL_SH}&sysOs=${SYS_OS}"
    fi

    if [[ -z $SYS_OS_LIKE ]] && [[ $SYS_OS ]]; then
      export SYS_OS_LIKE="${SYS_OS}${ID_LIKE:+_${(L)${ID_LIKE// /_}}}"
      export REQ_URL_SH="${REQ_URL_SH}&sysOsLike=${SYS_OS_LIKE}"
    fi

    if [[ -z $SYS_OS_VERS ]] && [[ $VERSION_ID ]]; then
      export SYS_OS_VERS="${(L)VERSION_ID}"
      export REQ_URL_SH="${REQ_URL_SH}&sysOsVers=${SYS_OS_VERS}"
    fi

    if [[ -z $SYS_OS_VERS_CODE ]] && [[ $VERSION_CODENAME ]]; then
      export SYS_OS_VERS_CODE="${(L)VERSION_CODENAME}"
      export REQ_URL_SH="${REQ_URL_SH}&sysOsVersCode=${SYS_OS_VERS_CODE}"
    fi
  fi
fi

# every gpu maker here, as sys_os_like lists its distros, primary or not and with a driver yet or not: on linux each pci
# display device but one passed to a vm (vfio-pci, pci-stub), which is the vm's, and a soc's gpu by its driver, as
# it is not on pci. a vm's own gpu is named for what it is, virtio, vmware or qemu, as that is all the vm sees
if [[ -z $SYS_GPU ]]; then
  _gpus=()
  if [[ $SYS_OS_PLAT == linux ]]; then
    for _dev in /sys/bus/pci/devices/*(N); do
      [[ $(< $_dev/class) == 0x03* ]] || continue
      case "${$(readlink $_dev/driver):t}" in
        vfio-pci|pci-stub) continue ;;
      esac
      case "$(< $_dev/vendor)" in
        0x10de) _gpus+=(nvidia) ;;
        0x1002) _gpus+=(amd) ;;
        0x8086) _gpus+=(intel) ;;
        0x1af4) _gpus+=(virtio) ;;
        0x15ad) _gpus+=(vmware) ;;
        0x1234|0x1b36) _gpus+=(qemu) ;;
      esac
    done
    for _card in /sys/class/drm/card<->(N); do
      case "${$(readlink $_card/device/driver):t}" in
        msm*|adreno) _gpus+=(qualcomm) ;;
        asahi) _gpus+=(apple) ;;
      esac
    done
  elif [[ $SYS_OS_PLAT == darwin && $SYS_CPU_ARCH == aarch64 ]]; then
    _gpus=(apple)
  fi
  if (( ${#_gpus} )); then
    export SYS_GPU="${(j:_:)${(ou)_gpus}}"
    export REQ_URL_SH="${REQ_URL_SH}&sysGpu=${SYS_GPU}"
  fi
fi

export SYS_USER="${(L)$(whoami)}"
export REQ_URL_SH="${REQ_URL_SH}&sysUser=${SYS_USER}"
