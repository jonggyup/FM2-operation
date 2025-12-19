#!/bin/bash

# Define session names to avoid empty variable errors
DST_SESSION="mig_dst"
BAK_SESSION="mig_bak"
for size in 1000000 200000 5000000 10000000 20000000 #40000000
do
    vm_size=$(( size / 1000000 + 10 ))
    screen -dmS "src" \
        ./apps/controller qemu-precopy src apps/vm-boot/redis.exp 4 ${vm_size}G vm_src.txt 100000000 #500000

    echo "Waiting for 10.10.20.254 to become reachable..."
    # Loop until a ping succeeds (timeout 1 sec, 1 packet)
    until ping -c1 -W1 10.10.20.254 &>/dev/null; do
        echo -n "."
        sleep 1
    done
    echo " Host is up!"

# FIX: DST_SESSION is now defined
ssh daberg304 "cd /home/jonggyu/working/qemu-study && screen -dmS \"$DST_SESSION\" ./apps/controller qemu-precopy dst 4 ${vm_size}G vm_dst.txt 1342177280B"
sleep 10
screen -dmS "$BAK_SESSION" bash -c "./apps/controller qemu-precopy backup 30 > QEMU_sensitivity_${size}_downtime.dat 2>&1"

ssh daberg1 "cd /home/jonggyu/nfs && ./redis_load_sensitivity.sh a ${size}"

{ ssh daberg1 "cd /home/jonggyu/nfs && ./redis_run_sensitivity.sh a ${size}" | tee "QEMU_sensitivity_${size}_perf.dat"; } &

    sleep 10
    if [ -f controller.pid ]; then
        sudo kill -SIGUSR1 "$(cat controller.pid)"
    else
        echo "Error: controller.pid not found"
    fi
    sleep 90
    sudo ./scripts/my_kill.sh
    ssh daberg304 "cd /home/jonggyu/working/qemu-study && sudo ./scripts/my_kill.sh"
    ssh daberg1 "sudo pkill -ef java"
done
