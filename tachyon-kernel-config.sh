#!/usr/bin/env bash
# Tachyon kernel config fix for Padavan SERCOMM RT-S1010.
# Run after pre-build.sh has downloaded the Padavan sources and before build_firmware.sh.
set -euo pipefail

ROOT="${PADAVAN_ROOT:-padavan-ng}"
CFG="$ROOT/trunk/configs/boards/SERCOMM/RT-S1010/kernel-3.4.x.config"

if [[ ! -f "$CFG" ]]; then
  echo "ERROR: RT-S1010 kernel config not found: $CFG" >&2
  exit 1
fi

set_kconfig() {
  local key="$1" value="$2"
  if grep -qE "^${key}=" "$CFG"; then
    sed -i -E "s|^${key}=.*|${key}=${value}|" "$CFG"
  elif grep -qE "^# ${key} is not set$" "$CFG"; then
    sed -i -E "s|^# ${key} is not set$|${key}=${value}|" "$CFG"
  else
    printf '%s=%s\n' "$key" "$value" >> "$CFG"
  fi
}

# TPROXY Kconfig symbols require EXPERIMENTAL, IPv4 mangle and
# NETFILTER_ADVANCED. The latter two are already enabled in the RT-S1010
# board config; set the missing prerequisite and explicit TPROXY symbols.
set_kconfig CONFIG_EXPERIMENTAL y
set_kconfig CONFIG_NETFILTER_TPROXY m
set_kconfig CONFIG_NETFILTER_XT_TARGET_TPROXY m
set_kconfig CONFIG_NETFILTER_XT_MATCH_SOCKET m

# Enable in-kernel IPSet. The firmware option CONFIG_FIRMWARE_INCLUDE_IPSET
# only selects userspace packaging; it does not enable these kernel symbols.
set_kconfig CONFIG_IP_SET m
set_kconfig CONFIG_IP_SET_MAX 256
set_kconfig CONFIG_NETFILTER_XT_SET m

# Match the IPSet type modules already being built/packaged by this Padavan
# tree. Kconfig will resolve symbols and dependencies during olddefconfig.
for sym in \
  CONFIG_IP_SET_BITMAP_IP \
  CONFIG_IP_SET_BITMAP_IPMAC \
  CONFIG_IP_SET_BITMAP_PORT \
  CONFIG_IP_SET_HASH_IP \
  CONFIG_IP_SET_HASH_IPMAC \
  CONFIG_IP_SET_HASH_IPMARK \
  CONFIG_IP_SET_HASH_IPPORT \
  CONFIG_IP_SET_HASH_IPPORTIP \
  CONFIG_IP_SET_HASH_IPPORTNET \
  CONFIG_IP_SET_HASH_MAC \
  CONFIG_IP_SET_HASH_NET \
  CONFIG_IP_SET_HASH_NETIFACE \
  CONFIG_IP_SET_HASH_NETNET \
  CONFIG_IP_SET_HASH_NETPORT \
  CONFIG_IP_SET_HASH_NETPORTNET \
  CONFIG_IP_SET_LIST_SET
do
  set_kconfig "$sym" m
done

echo "Applied Tachyon kernel config overrides to $CFG"
grep -E '^(CONFIG_EXPERIMENTAL|CONFIG_IP_SET=|CONFIG_IP_SET_MAX=|CONFIG_NETFILTER_XT_SET=|CONFIG_NETFILTER_TPROXY=|CONFIG_NETFILTER_XT_TARGET_TPROXY=|CONFIG_NETFILTER_XT_MATCH_SOCKET=)' "$CFG"
