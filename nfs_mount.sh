#!/bin/bash
srv_ip=10.10.20.10
sudo ip route replace ${srv_ip}/32 dev br0 src 10.10.20.13 scope link
sudo mount -t nfs daberg1:/home/jonggyu/nfs /home/jonggyu/working/nfs

