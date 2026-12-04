#!/usr/bin/env bash
set -euo pipefail

# Compatibility fix for BusyBox 1.37.0 built against Padavan's older Linux UAPI headers.
# BusyBox added CAN link configuration support, but older headers do not define
# several CAN control-mode flags and IFLA_CAN_TERMINATION.

BUSYBOX_IPLINK="padavan-ng/trunk/user/busybox/busybox-1.37.0/networking/libiproute/iplink.c"

if [[ ! -f "$BUSYBOX_IPLINK" ]]; then
    echo "ERROR: BusyBox source file not found: $BUSYBOX_IPLINK" >&2
    exit 1
fi

python3 - "$BUSYBOX_IPLINK" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
source = path.read_text()
marker = "static void do_set_can("
compat = r'''/* Padavan compatibility: CAN constants missing from older Linux UAPI headers. */
#if ENABLE_FEATURE_IP_LINK_CAN
#ifndef CAN_CTRLMODE_ONE_SHOT
#define CAN_CTRLMODE_ONE_SHOT       0x08
#endif
#ifndef CAN_CTRLMODE_BERR_REPORTING
#define CAN_CTRLMODE_BERR_REPORTING 0x10
#endif
#ifndef CAN_CTRLMODE_FD
#define CAN_CTRLMODE_FD             0x20
#endif
#ifndef CAN_CTRLMODE_PRESUME_ACK
#define CAN_CTRLMODE_PRESUME_ACK    0x40
#endif
#ifndef CAN_CTRLMODE_FD_NON_ISO
#define CAN_CTRLMODE_FD_NON_ISO     0x80
#endif
#ifndef IFLA_CAN_TERMINATION
#define IFLA_CAN_TERMINATION        11
#endif
#endif

'''

if "Padavan compatibility: CAN constants missing" in source:
    print("BusyBox CAN compatibility patch already present; no change needed.")
    raise SystemExit(0)

count = source.count(marker)
if count != 1:
    raise SystemExit(f"ERROR: expected exactly one '{marker}' marker, found {count}")

path.write_text(source.replace(marker, compat + marker, 1))
print(f"Applied BusyBox CAN compatibility patch: {path}")
PY
bash tachyon-kernel-config.sh
