#!/usr/bin/env bash
# detect.sh — platform and accelerator detection.
#
# Everything here only *observes*; it never changes the system. The vendor
# list and the driver thresholds track GPUStack's documented requirements:
# https://docs.gpustack.ai/latest/installation/requirements/
#
# These OMG_* variables are set here and read in checks.sh, which shellcheck
# cannot see when linting this file on its own.
# shellcheck disable=SC2034

# Populated by detect_platform
OMG_OS=''        # linux | darwin | windows | unknown
OMG_ARCH=''      # amd64 | arm64 | unknown
OMG_DISTRO=''    # e.g. "Ubuntu 24.04"
OMG_IS_WSL=0

# Populated by detect_accelerator
OMG_ACCEL=''         # nvidia | amd | ascend | hygon | metax | mthreads | iluvatar | cambricon | thead | none
OMG_ACCEL_NAME=''    # human label
OMG_ACCEL_DRIVER=''  # driver version string, when the vendor tool reports one
OMG_ACCEL_COUNT=0

# GPUStack v2 requires a driver that supports CUDA 12.8+. CUDA 12.8's minimum
# Linux driver is 570.26 — we threshold on the major to stay forgiving of
# vendor-specific point releases.
OMG_MIN_NVIDIA_DRIVER=570
# GPUStack v2 requires ROCm 7.0+.
OMG_MIN_ROCM=7.0

detect_platform() {
  case "$(uname -s)" in
    Linux)  OMG_OS=linux ;;
    Darwin) OMG_OS=darwin ;;
    MINGW*|MSYS*|CYGWIN*) OMG_OS=windows ;;
    *)      OMG_OS=unknown ;;
  esac

  case "$(uname -m)" in
    x86_64|amd64)  OMG_ARCH=amd64 ;;
    aarch64|arm64) OMG_ARCH=arm64 ;;
    *)             OMG_ARCH=unknown ;;
  esac

  if [ "$OMG_OS" = linux ]; then
    if [ -r /etc/os-release ]; then
      # shellcheck disable=SC1091
      OMG_DISTRO="$(. /etc/os-release && printf '%s %s' "${NAME:-Linux}" "${VERSION_ID:-}")"
    else
      OMG_DISTRO="$(uname -sr)"
    fi
    # WSL exposes "microsoft" in the kernel release string.
    if printf '%s' "$(uname -r)" | grep -qi microsoft; then
      OMG_IS_WSL=1
    fi
  elif [ "$OMG_OS" = darwin ]; then
    OMG_DISTRO="macOS $(sw_vers -productVersion 2>/dev/null || echo '?')"
  else
    OMG_DISTRO="$(uname -sr)"
  fi
}

_nvidia_probe() {
  have nvidia-smi || return 1
  local drv count
  drv="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -1 | tr -d ' ')"
  [ -z "$drv" ] && return 1
  count="$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | grep -c . || echo 0)"
  OMG_ACCEL=nvidia
  OMG_ACCEL_NAME="$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -1)"
  OMG_ACCEL_DRIVER="$drv"
  OMG_ACCEL_COUNT="$count"
  return 0
}

_amd_probe() {
  have amd-smi || have rocm-smi || return 1
  OMG_ACCEL=amd
  OMG_ACCEL_NAME='AMD GPU'
  # ROCm records its version in this file on a standard install.
  if [ -r /opt/rocm/.info/version ]; then
    OMG_ACCEL_DRIVER="$(head -1 /opt/rocm/.info/version 2>/dev/null | cut -d- -f1)"
  fi
  if have amd-smi; then
    OMG_ACCEL_COUNT="$(amd-smi static 2>/dev/null | grep -c '^GPU' || echo 0)"
  fi
  return 0
}

# The remaining vendors ship a single `*-smi` binary and no machine-readable
# version file we can rely on, so we detect presence only and let the operator
# confirm the driver against the vendor matrix.
_simple_probe() {
  local tool="$1" key="$2" label="$3"
  have "$tool" || return 1
  OMG_ACCEL="$key"
  OMG_ACCEL_NAME="$label"
  return 0
}

detect_accelerator() {
  OMG_ACCEL=none; OMG_ACCEL_NAME=''; OMG_ACCEL_DRIVER=''; OMG_ACCEL_COUNT=0

  _nvidia_probe && return 0
  _amd_probe && return 0
  _simple_probe npu-smi      ascend    'Ascend NPU'      && return 0
  _simple_probe hy-smi       hygon     'Hygon DCU'       && return 0
  _simple_probe mx-smi       metax     'MetaX GPU'       && return 0
  _simple_probe mthreads-gmi mthreads  'MThreads GPU'    && return 0
  _simple_probe ixsmi        iluvatar  'Iluvatar GPU'    && return 0
  _simple_probe cnmon        cambricon 'Cambricon MLU'   && return 0
  _simple_probe ppu-smi      thead     'T-Head PPU'      && return 0

  # Apple Silicon is worth naming explicitly: it is a real GPU, but GPUStack
  # v2 does not support macOS as a worker node at all.
  if [ "$OMG_OS" = darwin ] && [ "$OMG_ARCH" = arm64 ]; then
    OMG_ACCEL=none
    OMG_ACCEL_NAME='Apple Silicon (unsupported as a GPUStack worker)'
  fi
  return 0
}

# The docker runtime keyword each vendor's container toolkit registers.
accel_runtime_keyword() {
  case "$1" in
    nvidia)   printf 'nvidia' ;;
    amd)      printf 'amd' ;;
    ascend)   printf 'ascend' ;;
    mthreads) printf 'mthreads' ;;
    iluvatar) printf 'iluvatar' ;;
    *)        printf '' ;;   # vendors with no documented docker-info keyword
  esac
}
