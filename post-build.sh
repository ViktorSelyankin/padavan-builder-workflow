#!/usr/bin/env bash
set -euo pipefail

ROOT="padavan-ng/trunk"
KERNEL_CONFIG="$ROOT/linux-3.4.x/.config"
ROMFS="$ROOT/romfs"
DIAG="config-diagnostics"
rm -rf "$DIAG"
mkdir -p "$DIAG/configs" "$DIAG/source"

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

[[ ! -f "$KERNEL_CONFIG" ]] || cp "$KERNEL_CONFIG" kernel.config.audit
[[ ! -f "$ROOT/.config" ]] || cp "$ROOT/.config" firmware.config.audit
find "$ROMFS/lib/modules" -type f -name '*.ko' -print 2>/dev/null | sort > modules.manifest || true

# Preserve the exact effective configs and the source logic that maps firmware
# options to kernel Kconfig symbols. No config is modified by this diagnostic.
[[ ! -f "$ROOT/.config" ]] || cp "$ROOT/.config" "$DIAG/configs/trunk.config"
[[ ! -f "$KERNEL_CONFIG" ]] || cp "$KERNEL_CONFIG" "$DIAG/configs/kernel.config"
[[ ! -f "$ROOT/linux-3.4.x/.config.old" ]] || cp "$ROOT/linux-3.4.x/.config.old" "$DIAG/configs/kernel.config.old"
[[ ! -f "$ROOT/linux-3.4.x/Module.symvers" ]] || cp "$ROOT/linux-3.4.x/Module.symvers" "$DIAG/configs/Module.symvers"

# Board-specific configuration inputs, if present.
for f in "$ROOT/configs/boards/$CONFIG_VENDOR/$CONFIG_FIRMWARE_PRODUCT_ID"/*; do
  [[ -f "$f" ]] || continue
  case "$f" in
    *.config|*.mk|*.sh|*.txt) cp "$f" "$DIAG/configs/$(basename "$f")" ;;
  esac
done

{
  echo "=== Kernel config provenance ==="
  echo "Kernel config path: $KERNEL_CONFIG"
  echo "Kernel config SHA256: $(sha256sum "$KERNEL_CONFIG" 2>/dev/null | awk '{print $1}' || true)"
  echo "Firmware config path: $ROOT/.config"
  echo "Firmware config SHA256: $(sha256sum "$ROOT/.config" 2>/dev/null | awk '{print $1}' || true)"
  echo
  echo "=== Relevant firmware options in effective trunk config ==="
  grep -nE 'CONFIG_FIRMWARE_INCLUDE_(IPSET|TPROXY|WIREGUARD|AMNEZIAWG)|CONFIG_FIRMWARE_ENABLE_IPV6' "$ROOT/.config" 2>/dev/null || true
  echo
  echo "=== Relevant kernel symbols after olddefconfig ==="
  grep -nE '(^|# )(CONFIG_(IP_SET|NETFILTER_XT_TARGET_TPROXY|NETFILTER_TPROXY|TUN|NETFILTER_XT_MATCH_SOCKET|IP_NF_MANGLE|NETFILTER_XTABLES|NETFILTER)=|CONFIG_(IP_SET|NETFILTER_XT_TARGET_TPROXY|NETFILTER_TPROXY|TUN|NETFILTER_XT_MATCH_SOCKET|IP_NF_MANGLE|NETFILTER_XTABLES|NETFILTER) is not set)' "$KERNEL_CONFIG" 2>/dev/null || true
  echo
  echo "=== Source references: firmware options and kernel symbols ==="
  grep -RInE 'CONFIG_FIRMWARE_INCLUDE_(IPSET|TPROXY)|CONFIG_(IP_SET|NETFILTER_XT_TARGET_TPROXY|NETFILTER_TPROXY|TUN)' \
    "$ROOT"/configs "$ROOT"/linux-3.4.x/net/netfilter "$ROOT"/linux-3.4.x/drivers/net \
    --include='*.mk' --include='*.sh' --include='Makefile' --include='Kconfig' --include='*.config' 2>/dev/null | head -n 1200 || true
} > "$DIAG/config-mapping.txt"

# Save build/configuration scripts by path, with bounded size.
for f in "$ROOT/build_firmware.sh" "$ROOT/config_base" "$ROOT/config_base.6" "$ROOT/linux-3.4.x/net/netfilter/Kconfig" "$ROOT/linux-3.4.x/net/netfilter/Makefile"; do
  [[ -f "$f" ]] || continue
  cp --parents "$f" "$DIAG/source" 2>/dev/null || true
done

# Compact source excerpts around the mapping and kernel config generation.
find "$ROOT" -maxdepth 4 -type f \( -name '*.sh' -o -name '*.mk' -o -name 'Makefile' -o -name 'Kconfig' \) -print0 2>/dev/null |
  xargs -0 grep -nE 'COPY-CONFIG|olddefconfig|CONFIG_FIRMWARE_INCLUDE_IPSET|CONFIG_FIRMWARE_INCLUDE_TPROXY|CONFIG_IP_SET|NETFILTER_XT_TARGET_TPROXY' 2>/dev/null |
  head -n 1600 > "$DIAG/source/config-generation-hits.txt" || true

( cd "$DIAG" && find . -type f -print0 | sort -z | xargs -0 sha256sum ) > "$DIAG/SHA256SUMS"
tar -czf config-diagnostics.tar.gz "$DIAG"
echo "Created build-audit.txt, firmware.config.audit, kernel.config.audit, modules.manifest and config-diagnostics.tar.gz"
