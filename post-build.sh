#!/usr/bin/env bash
set -euo pipefail

ROOT="padavan-ng/trunk"
KERNEL_CONFIG="$ROOT/linux-3.4.x/.config"
ROMFS="$ROOT/romfs"

{
  echo "=== PADAVAN BUILD AUDIT ==="
  echo "Firmware: ${FW_FILE_NAME:-unknown}"
  echo "Padavan repository: ${PADAVAN_REPO:-unknown}"
  echo "Padavan branch: ${PADAVAN_BRANCH:-unknown}"
  echo "Requested commit: ${PADAVAN_COMMIT:-unknown}"
  echo "Resolved commit: ${PADAVAN_SOURCE_SHA:-unknown}"
  echo "Toolchain URL: ${PADAVAN_TOOLCHAIN_URL:-unknown}"
  echo "Toolchain SHA256: ${TOOLCHAIN_SHA256:-unknown}"
  echo "Vendor/product: ${CONFIG_VENDOR:-unknown}/${CONFIG_PRODUCT:-unknown}"
  echo "Firmware product ID: ${CONFIG_FIRMWARE_PRODUCT_ID:-unknown}"
  echo
  echo "=== FIRMWARE FILE ==="
  if [[ -n "${FW_FILE_NAME:-}" && -f "$ROOT/images/$FW_FILE_NAME" ]]; then
    stat -c 'Size: %s bytes' "$ROOT/images/$FW_FILE_NAME"
    sha256sum "$ROOT/images/$FW_FILE_NAME"
  fi
  echo
  echo "=== KERNEL CONFIGURATION: RELEVANT OPTIONS ==="
  if [[ -f "$KERNEL_CONFIG" ]]; then
    grep -E '^(CONFIG_.*(TPROXY|IP_SET|NF_CONNTRACK|NETFILTER|IP_ADVANCED_ROUTER|IP_MULTIPLE_TABLES|FWMARK|TUN)=|# CONFIG_.*(TPROXY|IP_SET|NF_CONNTRACK|NETFILTER|IP_ADVANCED_ROUTER|IP_MULTIPLE_TABLES|FWMARK|TUN) is not set)' "$KERNEL_CONFIG" || true
  else
    echo "ERROR: kernel .config not found at $KERNEL_CONFIG"
  fi
  echo
  echo "=== TPROXY / IPSET / VPN FILES IN ROMFS ==="
  find "$ROMFS" -type f \( -iname '*tproxy*' -o -iname '*ip_set*' -o -iname 'xt_set.ko' -o -iname 'wireguard.ko' -o -iname 'amneziawg.ko' \) -print 2>/dev/null | sort || true
  echo
  echo "=== MODULES DIRECTORY ==="
  find "$ROMFS/lib/modules" -type f -name '*.ko' -print 2>/dev/null | sort || true
  echo
  echo "=== ROMFS SIZE ==="
  du -sk "$ROMFS" 2>/dev/null || true
} > build-audit.txt

if [[ -f "$KERNEL_CONFIG" ]]; then
  cp "$KERNEL_CONFIG" kernel.config.audit
else
  printf 'Kernel .config missing: %s\n' "$KERNEL_CONFIG" > kernel.config.audit
fi

find "$ROMFS/lib/modules" -type f -name '*.ko' -print 2>/dev/null | sort > modules.manifest || true

echo "Created build-audit.txt, kernel.config.audit and modules.manifest"
