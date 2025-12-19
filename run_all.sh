#!/bin/bash

#(cd ../qemu-fm2/ && ./setup.sh)
#ssh daberg304 "cd /home/jonggyu/working/qemu-fm2 && ./setup.sh"

#./run-redis-fm2.sh
#./run-redis-fm2-lat.sh

#(cd ../qemu-default/ && ./setup.sh)
#ssh daberg304 "cd /home/jonggyu/working/qemu-default && ./setup.sh"

./run-redis-precopy-tcp.sh
#./run-redis-precopy-tcp-lat.sh

#(cd ../qemu-default-cxl/ && ./setup.sh)
#ssh daberg304 "cd /home/jonggyu/working/qemu-default-cxl && ./setup.sh"

#./run-redis-precopy-cxl.sh
#./run-redis-precopy-cxl-lat.sh

