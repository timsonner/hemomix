#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=versions.env
source "$ROOT_DIR/versions.env"

BLOOD_PREFIX=/usr/local/lib/blood-"$BLOOD_VERSION"
WGPU_STAMP=/usr/local/lib/wgpu-native-version

log() { printf '%s\n' "$*"; }

host_arch() {
  case "$(uname -m)" in
    x86_64) printf '%s\n' x86_64 ;;
    aarch64|arm64) printf '%s\n' aarch64 ;;
    *)
      log "unsupported CPU architecture: $(uname -m)"
      exit 1
      ;;
  esac
}

clang_major() {
  if ! command -v clang >/dev/null 2>&1; then
    printf '0\n'
    return
  fi
  clang --version | head -n1 | grep -oE '[0-9]+\.[0-9]+' | head -n1 | cut -d. -f1
}

verify_sha256() {
  local file=$1 expected=$2
  local got
  got=$(sha256sum "$file" | awk '{print $1}')
  if [ "$got" != "$expected" ]; then
    log "SHA-256 mismatch for $file (expected $expected, got $got)"
    exit 1
  fi
}

ensure_llvm_apt_repo() {
  local series=$1 major=$2
  if [ -f "/etc/apt/sources.list.d/apt-llvm-${major}.list" ]; then
    return
  fi
  curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key |
    sudo gpg --dearmor --yes -o "/usr/share/keyrings/apt-llvm-${major}.gpg"
  echo "deb [signed-by=/usr/share/keyrings/apt-llvm-${major}.gpg] https://apt.llvm.org/${series}/ llvm-toolchain-${series}-${major} main" |
    sudo tee "/etc/apt/sources.list.d/apt-llvm-${major}.list" >/dev/null
}

prefer_clang_version() {
  local major=$1
  if [ -x "/usr/bin/clang-${major}" ]; then
    sudo update-alternatives --install /usr/bin/clang clang "/usr/bin/clang-${major}" "$((major * 10))" >/dev/null 2>&1 || true
    sudo update-alternatives --install /usr/bin/clang++ clang++ "/usr/bin/clang++-${major}" "$((major * 10))" >/dev/null 2>&1 || true
    if [ -x "/usr/lib/llvm-${major}/bin/ld.lld" ]; then
      sudo ln -sf "/usr/lib/llvm-${major}/bin/ld.lld" /usr/bin/lld
    elif [ -x "/usr/bin/lld-${major}" ]; then
      sudo update-alternatives --install /usr/bin/lld lld "/usr/bin/lld-${major}" "$((major * 10))" >/dev/null 2>&1 || true
    fi
  fi
}

install_packages_apt() {
  sudo DEBIAN_FRONTEND=noninteractive apt-get update -y
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates curl gnupg pkg-config unzip \
    libfontconfig-dev libfreetype-dev libharfbuzz-dev \
    libwayland-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev \
    mesa-vulkan-drivers

  if [ "$(clang_major)" -lt "$CLANG_MIN" ]; then
    local series
    if [ -f /etc/os-release ]; then
      # shellcheck source=/dev/null
      . /etc/os-release
      case "${VERSION_CODENAME:-}" in
        noble) series=noble ;;
        jammy) series=jammy ;;
        bookworm) series=bookworm ;;
        *)
          log "cannot map Debian/Ubuntu release to apt.llvm.org series (${VERSION_CODENAME:-unknown})"
          exit 1
          ;;
      esac
    else
      log "missing /etc/os-release"
      exit 1
    fi
    ensure_llvm_apt_repo "$series" "$CLANG_MIN"
    sudo DEBIAN_FRONTEND=noninteractive apt-get update -y
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      "clang-${CLANG_MIN}" "lld-${CLANG_MIN}"
  fi

  prefer_clang_version "$CLANG_MIN"

  if [ "$(clang_major)" -lt "$CLANG_MIN" ]; then
    log "clang $(clang_major) is older than required ${CLANG_MIN}"
    exit 1
  fi
}

install_packages_pacman() {
  sudo pacman -Sy --needed --noconfirm \
    base-devel clang lld pkgconf curl ca-certificates unzip \
    freetype2 harfbuzz fontconfig wayland libxkbcommon libxcb \
    mesa vulkan-mesa-layers

  if [ "$(clang_major)" -lt "$CLANG_MIN" ]; then
    log "clang $(clang_major) is older than required ${CLANG_MIN}"
    exit 1
  fi
}

install_system_packages() {
  if command -v apt-get >/dev/null 2>&1; then
    install_packages_apt
  elif command -v pacman >/dev/null 2>&1; then
    install_packages_pacman
  else
    log "need apt-get (Debian/Ubuntu) or pacman (Arch)"
    exit 1
  fi
}

install_wgpu_native() {
  if [ -f "$WGPU_STAMP" ] && [ "$(cat "$WGPU_STAMP")" = "$WGPU_NATIVE_VERSION" ] && \
    [ -f /usr/local/lib/libwgpu_native.so ]; then
    log "wgpu-native $WGPU_NATIVE_VERSION already installed"
    return
  fi

  local arch zip sha url tmpdir
  arch=$(host_arch)
  case "$arch" in
    x86_64)
      zip=wgpu-linux-x86_64-release.zip
      sha=$WGPU_SHA256_LINUX_X86_64
      ;;
    aarch64)
      zip=wgpu-linux-aarch64-release.zip
      sha=$WGPU_SHA256_LINUX_AARCH64
      ;;
  esac
  url="${WGPU_RELEASE_BASE}/${zip}"
  tmpdir=$(mktemp -d)
  trap 'rm -rf "$tmpdir"' RETURN

  curl -fsSL -o "$tmpdir/wgpu.zip" "$url"
  verify_sha256 "$tmpdir/wgpu.zip" "$sha"
  unzip -q "$tmpdir/wgpu.zip" -d "$tmpdir/wgpu"

  sudo mkdir -p /usr/local/include /usr/local/lib
  sudo cp -a "$tmpdir/wgpu/include/webgpu" /usr/local/include/
  sudo install -m 0644 "$tmpdir/wgpu/lib/libwgpu_native.so" /usr/local/lib/libwgpu_native.so
  sudo ldconfig
  printf '%s\n' "$WGPU_NATIVE_VERSION" | sudo tee "$WGPU_STAMP" >/dev/null
  log "installed wgpu-native $WGPU_NATIVE_VERSION"
}

blood_installed() {
  command -v blood >/dev/null 2>&1 || return 1
  blood --version 2>/dev/null | grep -q "$BLOOD_VERSION"
}

install_blood() {
  if blood_installed; then
    log "Blood $BLOOD_VERSION already on PATH"
    return
  fi

  local arch archive sha url tmpdir
  arch=$(host_arch)
  case "$arch" in
    x86_64)
      archive="blood-${BLOOD_VERSION}-linux-x86_64.tar.gz"
      sha=$BLOOD_SHA256_LINUX_X86_64
      ;;
    aarch64)
      archive="blood-${BLOOD_VERSION}-linux-arm64.tar.gz"
      sha=$BLOOD_SHA256_LINUX_ARM64
      ;;
  esac
  url="${BLOOD_RELEASE_BASE}/${archive}"
  tmpdir=$(mktemp -d)
  trap 'rm -rf "$tmpdir"' RETURN

  curl -fsSL -o "$tmpdir/blood.tar.gz" "$url"
  verify_sha256 "$tmpdir/blood.tar.gz" "$sha"

  sudo mkdir -p "$BLOOD_PREFIX"
  sudo tar -xzf "$tmpdir/blood.tar.gz" -C "$BLOOD_PREFIX"
  sudo ln -sf "$BLOOD_PREFIX/blood" /usr/local/bin/blood
  sudo ln -sf "$BLOOD_PREFIX/blood-dev" /usr/local/bin/blood-dev

  if ! blood_installed; then
    log "Blood install failed (blood --version does not report $BLOOD_VERSION)"
    exit 1
  fi
  log "installed Blood $BLOOD_VERSION under $BLOOD_PREFIX"
}

cd /tmp
install_system_packages
install_wgpu_native
install_blood
log "bootstrap complete"