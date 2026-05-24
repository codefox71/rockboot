#!/bin/sh
# rockboot.sh — auto-mount /dev/mmcblk1p1 and enable 7GB swapfile
# Install: copy to /etc/init.d/rockboot, then run:
#   chmod +x /etc/init.d/rockboot
#   update-rc.d rockboot defaults   (sysvinit / BusyBox)
#  OR
#   ln -s /etc/init.d/rockboot /etc/rc3.d/S99rockboot

DEV=/dev/mmcblk1p1
MP=/mnt/mmcblk1p1
SWAPFILE=/mnt/mmcblk1p1/swapfile.swap
SWAP_MB=7168          # 7 GB
LOG=/var/log/rockboot.log

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" | tee -a "$LOG"; }

# ── wait for device (up to 30s) ──────────────────────────────
log "waiting for $DEV ..."
i=0
while [ ! -b "$DEV" ] && [ $i -lt 30 ]; do
    sleep 1; i=$((i+1))
done

if [ ! -b "$DEV" ]; then
    log "ERROR: $DEV not found after 30s, giving up"
    exit 1
fi
log "$DEV found"

# ── format if no filesystem ──────────────────────────────────
FSTYPE=$(blkid -o value -s TYPE "$DEV" 2>/dev/null || true)
if [ -z "$FSTYPE" ]; then
    log "no filesystem on $DEV — formatting ext4"
    mkfs.ext4 -F -L rockdata "$DEV" >> "$LOG" 2>&1
    FSTYPE=ext4
fi
log "filesystem: $FSTYPE"

# ── mount ────────────────────────────────────────────────────
mkdir -p "$MP"
if grep -q "$MP" /proc/mounts 2>/dev/null; then
    log "$MP already mounted"
else
    mount -t "$FSTYPE" "$DEV" "$MP"
    log "mounted $DEV -> $MP"
fi

# ── swapfile ─────────────────────────────────────────────────
SWAP_BYTES=$((SWAP_MB * 1024 * 1024))

if grep -q "$SWAPFILE" /proc/swaps 2>/dev/null; then
    log "swap already active"
else
    # create file if missing or wrong size
    if [ ! -f "$SWAPFILE" ] || \
       [ "$(stat -c%s "$SWAPFILE" 2>/dev/null)" != "$SWAP_BYTES" ]; then
        log "creating ${SWAP_MB}MB swapfile at $SWAPFILE ..."
        dd if=/dev/zero of="$SWAPFILE" bs=1M count=$SWAP_MB >> "$LOG" 2>&1
        chmod 600 "$SWAPFILE"
        mkswap "$SWAPFILE" >> "$LOG" 2>&1
        log "swapfile created"
    fi
    swapon "$SWAPFILE"
    log "swap enabled"
fi

log "rockboot done"
exit 0
