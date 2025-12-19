#!/bin/bash
REG=1   # you said id1

# 0) Clean that region
sudo daxctl destroy-device -r $REG all --force || true

# 1) Reserve first 64 GiB as a hidden device (keeps the offset)
#    -> This creates /dev/daxX.Y; we immediately hide it so only the reservation remains.
sudo daxctl create-device -r $REG -s 64G
sudo daxctl create-device -r $REG
sudo daxctl reconfigure-device dax1.2 --mode=devdax --force

