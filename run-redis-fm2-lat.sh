#!/bin/bash
#2set -euo pipefail
set -x

WKLD_LIST=(d f)
PING_IP=10.10.20.254      # IP to validate VM network
PING_RETRIES=5            # max ping attempts before giving up
MIGRATION_TIMEOUT=700     # seconds to wait for migration completion by file

trap 'pkill -f "^promo " 2>/dev/null || true
      screen -wipe >/dev/null 2>&1 || true' EXIT

# ─── Helper functions ──────────────────────────────────────────────────────────
launch_src_vm() {
    local session=$1
    screen -dmS "$session" \
        ./apps/controller shm src apps/vm-boot/redis.exp 4 60G vm_src.txt 5000000
}

wait_for_ping() {
    local tries=0
    until ping -c1 -W2 "$PING_IP" >/dev/null 2>&1; do
        ((tries++))
        [[ $tries -ge $PING_RETRIES ]] && return 1
        sleep 20
    done
}

# Wait for migration by tailing the per-workload downtime log for the marker line.
wait_for_migration_by_file() {
    local file="$1"
    local timeout="${2:-$MIGRATION_TIMEOUT}"
    local elapsed=0
    while (( elapsed < timeout )); do
        if [[ -f "$file" ]] && grep -q "Migration end" "$file"; then
            return 0
        fi
        sleep 1
        ((elapsed++))
    done
    return 1
}

export CXLSHM_PATH=/dev/shm/my_shared_memory   # optional; this is default
export CXLSHM_NODE=1                          # ensure allocation on node 2

# ─── Main loop ─────────────────────────────────────────────────────────────────
for wkld in "${WKLD_LIST[@]}"; do
    SRC_SESSION="vm_src_${wkld}"
    DST_SESSION="vm_dst_${wkld}"
    BAK_SESSION="vm_backup_${wkld}"
    DONEFILE="fm2_redis_downtime_${wkld}_lat.dat"

    rm -f /dev/shm/my_shared_memory

    # Clean any stale screen sessions
    screen -S "$SRC_SESSION" -X quit 2>/dev/null || true
    screen -S "$DST_SESSION" -X quit 2>/dev/null || true
    screen -S "$BAK_SESSION" -X quit 2>/dev/null || true

    # Clean stale migration-done file to avoid false positives
    rm -f "$DONEFILE" || true

    # -------- Launch source VM with network verification ----------------------
    until launch_src_vm "$SRC_SESSION" && wait_for_ping; do
        echo "Ping failed; restarting source VM."
        ./scripts/my_kill.sh
        screen -S "$SRC_SESSION" -X quit 2>/dev/null || true
    done

    sleep 10

    # -------- Workload --------------------------------------------------------
#    ./redis_load.sh "$wkld"
    ssh daberg1 "cd /home/jonggyu/nfs && ./redis_load.sh $wkld"
    sleep 10

    # -------- Launch destination VM and start backup logger -------------------
    ssh daberg304 "cd /home/jonggyu/working/qemu-study && screen -dmS \"$DST_SESSION\" ./apps/controller shm dst 4 60G vm_dst.txt 1342177280B"
    sleep 20

    # Backup/logger process writes the downtime log we monitor for "Migration end"
    screen -dmS "$BAK_SESSION" bash -c "./apps/controller shm backup 20 > fm2_redis_downtime_${wkld}_lat.dat 2>&1"

    sleep 10
#    { ./redis_run_lat.sh "$wkld" "fm2" | tee "tmp"; } &
#    { ssh daberg1 "cd /home/jonggyu/nfs && ./redis_run_lat.sh $wkld fm2" | tee tmp; }
#    sleep 10
#    { ssh daberg1 "cd /home/jonggyu/nfs && ./redis_run_lat.sh $wkld fm2" | tee tmp; }
#    sleep 10
    { ssh daberg1 "cd /home/jonggyu/nfs && ./redis_run_lat.sh $wkld fm2" | tee tmp; } &
    redis_run_pid=$!
    sleep 10

    [[ -f controller.pid ]] || { echo "controller.pid missing"; ./scripts/my_kill.sh; exit 1; }
    sudo kill -SIGUSR1 "$(cat controller.pid)"

    wait
	
    sudo ./scripts/my_kill.sh
    ssh daberg304 "cd /home/jonggyu/working/qemu-study && sudo ./scripts/my_kill.sh"
    ssh daberg1 "sudo pkill -ef java"

done
mv /home/jonggyu/working/nfs/*.dat ./
