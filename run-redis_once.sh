#!/bin/bash


# Define session names to avoid empty variable errors
DST_SESSION="mig_dst"
BAK_SESSION="mig_bak"
screen -dmS "src" \
    ./apps/controller shm src apps/vm-boot/redis.exp 4 20G vm_src.txt 1000000

echo "Waiting for 10.10.20.254 to become reachable..."
# Loop until a ping succeeds (timeout 1 sec, 1 packet)
until ping -c1 -W1 10.10.20.254 &>/dev/null; do
    echo -n "."
    sleep 1
done
echo " Host is up!"

# FIX: DST_SESSION is now defined
ssh daberg304 "cd /home/jonggyu/working/qemu-study && screen -dmS \"$DST_SESSION\" ./apps/controller shm dst 4 20G vm_dst.txt 1342177280B"
sleep 20
screen -dmS "$BAK_SESSION" bash -c "./apps/controller shm backup 10 > ${1}_ablation_downtime.dat 2>&1"
ssh daberg1 "cd /home/jonggyu/nfs && ./redis_load.sh a"

{ ssh daberg1 "cd /home/jonggyu/nfs && ./redis_run.sh a" | tee "${1}_ablation_perf.dat"; } &

sleep 20
if [ -f controller.pid ]; then
    sudo kill -SIGUSR1 "$(cat controller.pid)"
else
    echo "Error: controller.pid not found"
fi
sleep 30
sudo ./scripts/my_kill.sh
ssh daberg304 "cd /home/jonggyu/working/qemu-study && sudo ./scripts/my_kill.sh"
ssh daberg1 "sudo pkill -ef java"

