#!/system/bin/sh
MODDIR="${0%/*}"
LOGFILE="$MODDIR/service.log"

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$LOGFILE"
}

apply_power_assistant() {
    local stage="$1"
    local cur
    cur="$(settings get global power_button_long_press 2>/dev/null)"
    if [ "$cur" != "5" ]; then
        settings put global power_button_long_press 5
        log "[$stage] power_button_long_press: $cur -> 5"
    else
        log "[$stage] power_button_long_press already 5"
    fi
}

: > "$LOGFILE"
log "Module service.sh started"

# 1. Wait for boot_completed
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$i" -lt 120 ]; do
    sleep 1
    i=$((i + 1))
done
log "boot_completed=1 after ${i}s"

# Give PowerKeyRule.init() a brief moment to finish
sleep 3
apply_power_assistant "boot"

# 2. Wait for user unlock (storage decrypted) up to 120s
j=0
while [ ! -d "/sdcard/Android" ] && [ "$j" -lt 120 ]; do
    sleep 1
    j=$((j + 1))
done
if [ -d "/sdcard/Android" ]; then
    log "User unlocked after ${j}s"
    sleep 2
    apply_power_assistant "unlock"
fi

# 3. Final check after 10s
sleep 10
apply_power_assistant "final"
log "Done"
