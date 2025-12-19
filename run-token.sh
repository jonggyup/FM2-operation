#!/bin/bash


# Define session names to avoid empty variable errors
DST_SESSION="mig_dst"
BAK_SESSION="mig_bak"
# ---------------- PRE-COPY LOOP ----------------

    # FIX: Added '&' to background the source controller (assuming it blocks). 
    # If it auto-daemonizes, you can remove the '&'.
    screen -dmS "src" \
        ./apps/controller shm src apps/vm-boot/redis.exp 4 40G vm_src.txt 1000000

    echo "Waiting for 10.10.20.254 to become reachable..."
    # Loop until a ping succeeds (timeout 1 sec, 1 packet)
    until ping -c1 -W1 10.10.20.254 &>/dev/null; do
        echo -n "."
        sleep 1
    done
    echo " Host is up!"

    # FIX: DST_SESSION is now defined
    ssh daberg304 "cd /home/jonggyu/working/qemu-study && screen -dmS \"$DST_SESSION\" ./apps/controller shm dst 4 40G vm_dst.txt 1342177280B"
    sleep 20
    screen -dmS "$BAK_SESSION" bash -c "./apps/controller shm backup 30 > FM2_token_downtime.dat 2>&1"
    sleep 5
    if [ -f controller.pid ]; then
        sudo kill -SIGUSR1 "$(cat controller.pid)"
    else
        echo "Error: controller.pid not found"
    fi
    sleep 5
    ssh root@10.10.20.254 "cd /root/ && python3 tokenizer.py" | tee "token-FM2.dat"
    sleep 5
    sudo ./scripts/my_kill.sh
    ssh daberg304 "cd /home/jonggyu/working/qemu-study && sudo ./scripts/my_kill.sh"
    rm -f controller.pid

    (cd ../qemu-default/ && ./setup.sh)
    ssh daberg304 "cd /home/jonggyu/working/qemu-default && ./setup.sh"


# ---------------- PRE-COPY LOOP ----------------

    # FIX: Added '&' to background the source controller (assuming it blocks). 
    # If it auto-daemonizes, you can remove the '&'.
    screen -dmS "src" \
        ./apps/controller qemu-precopy src apps/vm-boot/redis.exp 4 40G vm_src.txt 1000000000

    echo "Waiting for 10.10.20.254 to become reachable..."
    # Loop until a ping succeeds (timeout 1 sec, 1 packet)
    until ping -c1 -W1 10.10.20.254 &>/dev/null; do
        echo -n "."
        sleep 1
    done
    echo " Host is up!"

    # FIX: DST_SESSION is now defined
    ssh daberg304 "cd /home/jonggyu/working/qemu-study && screen -dmS \"$DST_SESSION\" ./apps/controller qemu-precopy dst 4 40G vm_dst.txt 1342177280B"
    sleep 20
    screen -dmS "$BAK_SESSION" bash -c "./apps/controller qemu-precopy backup 30 > QEMU-precopy_token_downtime.dat 2>&1"
    sleep 5
    if [ -f controller.pid ]; then
        sudo kill -SIGUSR1 "$(cat controller.pid)"
    else
        echo "Error: controller.pid not found"
    fi
    sleep 5
    ssh root@10.10.20.254 "cd /root/ && python3 tokenizer.py" | tee "token-QEMU-precopy.dat"
    sudo ./scripts/my_kill.sh
    ssh daberg304 "cd /home/jonggyu/working/qemu-study && sudo ./scripts/my_kill.sh"
    rm -f controller.pid

    sleep 10

# ---------------- POST-COPY LOOP ----------------

screen -dmS "src" \
    ./apps/controller qemu-postcopy src apps/vm-boot/redis.exp 4 40G vm_src.txt 1000000000
until ping -c1 -W1 10.10.20.254 &>/dev/null; do
    echo -n "."
    sleep 1
done
echo " Host is up!"

ssh daberg304 "cd /home/jonggyu/working/qemu-study && screen -dmS \"$DST_SESSION\" ./apps/controller qemu-postcopy dst 4 40G vm_dst.txt 1342177280B"
sleep 10
screen -dmS "$BAK_SESSION" bash -c "./apps/controller qemu-postcopy backup 30 > QEMU-postcopy_token_downtime.dat 2>&1"
sleep 5
if [ -f controller.pid ]; then
    sudo kill -SIGUSR1 "$(cat controller.pid)"
fi
sleep 5
    ssh root@10.10.20.254 "cd /root/ && python3 tokenizer.py" | tee "token-QEMU-postcopy.dat"
sudo ./scripts/my_kill.sh
ssh daberg304 "cd /home/jonggyu/working/qemu-study && sudo ./scripts/my_kill.sh"
rm -f controller.pid


screen -dmS "src" \
    ./apps/controller qemu-postcopy src apps/vm-boot/redis.exp 4 40G vm_src.txt 1000000000

until ping -c1 -W1 10.10.20.254 &>/dev/null; do
    echo -n "."
    sleep 1
done
ssh root@10.10.20.254 "cd /root/ && python3 tokenizer.py" | tee "token-NOMIG.dat"
sudo ./scripts/my_kill.sh
