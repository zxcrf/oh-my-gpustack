#!/usr/bin/env bash
# checks.sh — the individual preflight checks.
#
# Each check_* function prints its own pass/warn/fail lines and always returns
# 0; the tallies in common.sh decide the exit code. Nothing here mutates the
# host.

# --- OS / role -------------------------------------------------------------

# GPUStack v2 rules (docs/installation/installation.md):
#   - workers: Linux only, Docker required, Docker Desktop NOT supported
#   - server: any OS with Docker, including Docker Desktop
check_os() {
  section "operating system"
  info "$OMG_DISTRO  ($OMG_ARCH)"

  case "$OMG_ARCH" in
    amd64|arm64) pass "architecture $OMG_ARCH is supported" ;;
    *) fail "unsupported architecture: $(uname -m)" \
            "GPUStack supports AMD64 and ARM64 only." ;;
  esac

  if [ "$OMG_ROLE" = worker ] || [ "$OMG_ROLE" = both ]; then
    case "$OMG_OS" in
      linux)
        if [ "$OMG_IS_WSL" = 1 ]; then
          warn "running under WSL2" \
               "Supported, but do NOT use Docker Desktop as the container runtime — install Docker Engine inside the WSL distro."
        else
          pass "Linux — supported for worker nodes"
        fi
        ;;
      darwin)
        fail "macOS cannot be a GPUStack worker node" \
             "GPUStack v2 supports Linux workers only. This machine can still run the server (--role server)."
        ;;
      windows)
        fail "Windows cannot be a GPUStack worker node" \
             "Use WSL2 with Docker Engine installed inside the distro."
        ;;
      *)
        fail "unrecognised operating system" "GPUStack workers require Linux."
        ;;
    esac
  else
    pass "server role — any OS with Docker is supported"
  fi
}

# --- docker ----------------------------------------------------------------

check_docker() {
  section "container runtime"

  if ! have docker; then
    fail "docker not found" \
         "GPUStack v2 is distributed as a container image; installing from PyPI is not supported. See https://docs.docker.com/engine/install/"
    return 0
  fi

  local ver
  ver="$(docker version --format '{{.Server.Version}}' 2>/dev/null)"
  if [ -z "$ver" ]; then
    fail "docker is installed but the daemon is not reachable" \
         "Start it (systemctl start docker) or check that your user is in the 'docker' group."
    return 0
  fi
  pass "docker daemon reachable (server $ver)"

  local os_line
  os_line="$(docker info --format '{{.OperatingSystem}}' 2>/dev/null)"
  if printf '%s' "$os_line" | grep -qi 'docker desktop'; then
    if [ "$OMG_ROLE" = server ]; then
      pass "Docker Desktop detected — supported for the server role"
    else
      fail "Docker Desktop detected, but worker nodes do not support it" \
           "Install Docker Engine directly on a Linux host (or inside your WSL2 distro) for worker nodes."
    fi
  else
    pass "Docker Engine detected ($os_line)"
  fi
}

# --- accelerator -----------------------------------------------------------

check_accelerator() {
  section "accelerator"

  if [ "$OMG_ROLE" = server ]; then
    info "server role — no GPU required on this node"
  fi

  if [ "$OMG_ACCEL" = none ]; then
    if [ "$OMG_ROLE" = server ]; then
      pass "no accelerator found (fine for a server-only node)"
    else
      fail "no supported accelerator detected${OMG_ACCEL_NAME:+ — $OMG_ACCEL_NAME}" \
           "Install the vendor driver first. Supported: NVIDIA, AMD, Ascend, Hygon, MetaX, MThreads, Iluvatar, Cambricon, T-Head."
    fi
    return 0
  fi

  info "${OMG_ACCEL_NAME:-$OMG_ACCEL}${OMG_ACCEL_COUNT:+  ×$OMG_ACCEL_COUNT}"

  case "$OMG_ACCEL" in
    nvidia)
      if vercmp_ge "$OMG_ACCEL_DRIVER" "$OMG_MIN_NVIDIA_DRIVER"; then
        pass "NVIDIA driver $OMG_ACCEL_DRIVER supports CUDA 12.8+"
      else
        fail "NVIDIA driver $OMG_ACCEL_DRIVER is too old" \
             "GPUStack v2 needs a driver supporting CUDA 12.8+ (>= ${OMG_MIN_NVIDIA_DRIVER}.26). Upgrade from https://www.nvidia.com/en-us/drivers/"
      fi
      ;;
    amd)
      if [ -n "$OMG_ACCEL_DRIVER" ]; then
        if vercmp_ge "$OMG_ACCEL_DRIVER" "$OMG_MIN_ROCM"; then
          pass "ROCm $OMG_ACCEL_DRIVER meets the >= $OMG_MIN_ROCM requirement"
        else
          fail "ROCm $OMG_ACCEL_DRIVER is too old" \
               "GPUStack v2 requires ROCm >= $OMG_MIN_ROCM."
        fi
      else
        warn "AMD GPU found but the ROCm version could not be read" \
             "Confirm manually that ROCm >= $OMG_MIN_ROCM is installed (check /opt/rocm/.info/version)."
      fi
      ;;
    *)
      warn "${OMG_ACCEL_NAME} detected — driver version not machine-readable" \
           "Verify the driver and toolkit against https://docs.gpustack.ai/latest/installation/requirements/"
      ;;
  esac

  # Container toolkit: the vendor runtime must be registered with docker.
  local keyword
  keyword="$(accel_runtime_keyword "$OMG_ACCEL")"
  if [ -z "$keyword" ]; then
    note "no documented docker-info keyword for this vendor; skipping toolkit check"
    return 0
  fi
  if ! have docker; then
    return 0
  fi
  if docker info 2>/dev/null | grep -qi "$keyword"; then
    pass "${OMG_ACCEL} container toolkit registered with docker"
  else
    fail "${OMG_ACCEL} container toolkit is not configured" \
         "docker info does not mention '$keyword'. Install the vendor container toolkit and restart the docker daemon."
  fi
}

# --- time sync -------------------------------------------------------------

# The docs call NTP a hard requirement: nodes need consistent clocks to keep
# state in sync.
check_time_sync() {
  section "time synchronisation"

  if [ "$OMG_OS" != linux ]; then
    pass "clock managed by the OS on $OMG_OS"
    return 0
  fi

  if have timedatectl; then
    local synced
    synced="$(timedatectl show -p NTPSynchronized --value 2>/dev/null)"
    case "$synced" in
      yes) pass "clock is NTP-synchronised" ; return 0 ;;
      no)  fail "NTP is configured but the clock is not synchronised" \
                "Run: timedatectl set-ntp true, then check 'timedatectl status'." ; return 0 ;;
    esac
  fi

  if have chronyc || have ntpq || pgrep -x systemd-timesyncd >/dev/null 2>&1; then
    pass "an NTP daemon is present"
  else
    fail "no NTP client found" \
         "GPUStack requires NTP so cluster nodes agree on time. Install chrony or systemd-timesyncd."
  fi
}

# --- ports -----------------------------------------------------------------

# Port inventory from docs/installation/requirements.md#port-requirements.
# For the two inference ranges we probe the boundaries rather than all 1064
# ports — a conflict is almost always a whole service, not one stray port.
OMG_PORTS_SERVER='80 443 10161 30080 5432'
OMG_PORTS_WORKER='10150 10151 40000 40063 41000 41999'
OMG_PORTS_GATEWAY='18443 15000 15021 15090 9876 15010 15012 15020 8888 15051'

_port_listeners() {
  # Prints whatever the platform can tell us about listeners on $1, or nothing.
  local port="$1"
  if have ss; then
    ss -ltnH 2>/dev/null | awk -v p=":$port\$" '$4 ~ p {print $4}'
  elif have lsof; then
    lsof -nP -iTCP:"$port" -sTCP:LISTEN 2>/dev/null | awk 'NR>1 {print $1}'
  elif have netstat; then
    netstat -an 2>/dev/null | grep -E "[.:]${port}[[:space:]].*LISTEN"
  fi
}

check_ports() {
  section "port availability"

  local want=''
  case "$OMG_ROLE" in
    server) want="$OMG_PORTS_SERVER $OMG_PORTS_GATEWAY" ;;
    worker) want="$OMG_PORTS_WORKER $OMG_PORTS_GATEWAY" ;;
    both)   want="$OMG_PORTS_SERVER $OMG_PORTS_WORKER $OMG_PORTS_GATEWAY" ;;
  esac

  if ! have ss && ! have lsof && ! have netstat; then
    warn "cannot inspect listening ports" "None of ss/lsof/netstat is available."
    return 0
  fi

  local busy='' p
  for p in $want; do
    if [ -n "$(_port_listeners "$p")" ]; then
      busy="$busy $p"
    fi
  done

  if [ -z "$busy" ]; then
    pass "all required ports are free" "checked:$(printf ' %s' "$want" | tr -s ' ')"
  else
    fail "ports already in use:$busy" \
         "Stop the conflicting service, or remap where GPUStack allows it (the UI port via -p, see docs/ports.md)."
  fi
}

# --- disk ------------------------------------------------------------------

# Model weights land in the docker data root, not in $HOME. A 70B model in
# BF16 is ~140 GiB, so the default warning line is deliberately generous.
OMG_MIN_DISK_GB=100

check_disk() {
  section "disk space"

  local root avail_kb avail_gb
  root="$(docker info --format '{{.DockerRootDir}}' 2>/dev/null)"
  [ -z "$root" ] && root=/var/lib/docker
  [ -d "$root" ] || root=/

  avail_kb="$(df -Pk "$root" 2>/dev/null | awk 'NR==2 {print $4}')"
  if [ -z "$avail_kb" ]; then
    warn "could not determine free space for $root"
    return 0
  fi
  avail_gb=$((avail_kb / 1024 / 1024))

  if [ "$avail_gb" -ge "$OMG_MIN_DISK_GB" ]; then
    pass "${avail_gb} GiB free on $root"
  else
    warn "only ${avail_gb} GiB free on $root" \
         "Model weights are stored here. Budget >= ${OMG_MIN_DISK_GB} GiB, far more for large models."
  fi
}

# --- network ---------------------------------------------------------------

_reachable() {
  # HEAD the URL with a short timeout; success means "we got any HTTP status".
  curl -sS -o /dev/null --connect-timeout 5 --max-time 10 -I "$1" >/dev/null 2>&1
}

check_network() {
  section "network reachability"

  if ! have curl; then
    warn "curl not found — skipping reachability checks"
    return 0
  fi

  if _reachable https://registry-1.docker.io/v2/; then
    pass "Docker Hub reachable"
  elif _reachable https://quay.io/; then
    warn "Docker Hub unreachable, but quay.io works" \
         "Start GPUStack from the mirror: quay.io/gpustack/gpustack --system-default-container-registry quay.io"
  else
    fail "neither Docker Hub nor quay.io is reachable" \
         "The GPUStack image cannot be pulled. Configure a proxy or a registry mirror."
  fi

  local hf=0 ms=0
  _reachable https://huggingface.co/ && hf=1
  _reachable https://modelscope.cn/ && ms=1

  if [ "$hf" = 1 ] && [ "$ms" = 1 ]; then
    pass "Hugging Face and ModelScope both reachable"
  elif [ "$ms" = 1 ]; then
    warn "Hugging Face unreachable; ModelScope reachable" \
         "Deploy models from the ModelScope source in the UI, or set an HF endpoint mirror."
  elif [ "$hf" = 1 ]; then
    pass "Hugging Face reachable" "ModelScope unreachable — expected outside mainland China."
  else
    warn "no model registry reachable" \
         "You will need local-path model deployment or an internal mirror (see the air-gapped install docs)."
  fi
}
