#!/bin/bash

# ==============================================================================
# Script: setup_cxl_memory.sh
# Description: This script targets specific CXL devices by their PCI address
#              to online or offline their associated memory blocks directly
#              via the sysfs filesystem.
#
# !! IMPORTANT WARNING !!
# This script attempts to manage memory blocks directly without using daxctl.
# Due to limitations in how the Linux kernel exposes memory from multiple
# physical devices that are mapped to a single logical NUMA node, this
# script CANNOT DISTINGUISH BETWEEN DEVICES ON THE SAME NODE.
#
# - Disabling a device will OFFLINE ALL MEMORY on its shared NUMA node.
# - Enabling a device will ONLINE ALL MEMORY on its shared NUMA node.
#
# This can have unintended consequences if multiple devices share a node.
# The kernel-intended method for this operation is 'daxctl reconfigure-device'.
# USE THIS SCRIPT WITH EXTREME CAUTION.
#
# Usage:
#   sudo ./setup_cxl_memory.sh --enable <pci_addr> --disable <pci_addr>
# ==============================================================================

# --- Default Configuration ---
PCI_ENABLE=""
PCI_DISABLE=""

# --- Argument Parsing ---
if [[ $# -eq 0 ]]; then
    echo "Error: No arguments provided."
    echo "Usage: $0 --enable <pci_addr> --disable <pci_addr>"
    exit 1
fi

while [[ $# -gt 0 ]]; do
  key="$1"
  case $key in
    --enable)
      PCI_ENABLE="$2"
      shift # past argument
      shift # past value
      ;;
    --disable)
      PCI_DISABLE="$2"
      shift # past argument
      shift # past value
      ;;
    *)    # unknown option
      echo "Unknown option: $1"
      echo "Usage: $0 --enable <pci_addr> --disable <pci_addr>"
      exit 1
      ;;
  esac
done

# --- Script Body ---

# Exit immediately if a command exits with a non-zero status.
set -e

# --- Sanity Checks ---

# 1. Check for root privileges
if [[ $EUID -ne 0 ]]; then
   echo "Error: This script must be run as root. Please use 'sudo'."
   exit 1
fi

echo "--- CXL/DAX Memory sysfs Management Script ---"
[ -n "$PCI_ENABLE" ] && echo "Will attempt to online memory associated with:  $PCI_ENABLE"
[ -n "$PCI_DISABLE" ] && echo "Will attempt to offline memory associated with: $PCI_DISABLE"
echo -e "\033[1;31mWARNING: This script will affect ALL memory on the NUMA node shared by the target device.\033[0m"
read -p "Are you sure you want to continue? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Operation cancelled."
    exit 1
fi

# --- Helper Function ---
# Gets the NUMA node for a given PCI address from sysfs.
get_numa_node_from_pci() {
  local pci_addr=$1
  local full_pci_addr="0000:${pci_addr}"
  local pci_path="/sys/bus/pci/devices/${full_pci_addr}"

  if [ ! -d "$pci_path" ]; then
    pci_path="/sys/bus/pci/devices/${pci_addr}"
  fi

  if [ ! -f "${pci_path}/numa_node" ]; then
    echo "-1" # Sentinel for not found
    return
  fi

  cat "${pci_path}/numa_node"
}

# --- Step 1: Disable Memory Blocks ---
if [ -n "$PCI_DISABLE" ]; then
  echo
  echo "[Step 1] Processing disable request for '$PCI_DISABLE'..."
  NODE_TO_DISABLE=$(get_numa_node_from_pci "$PCI_DISABLE")

  if [ "$NODE_TO_DISABLE" == "-1" ]; then
    echo "  -> Could not find a NUMA node associated with PCI address $PCI_DISABLE. Skipping."
  else
    echo "  -> Found NUMA node $NODE_TO_DISABLE. Offlining ALL memory blocks on this node."
    NODE_PATH="/sys/devices/system/node/node${NODE_TO_DISABLE}"
    find "$NODE_PATH" -type f -name "state" -path "*/memory*/state" | while read -r state_file; do
      if [[ "$(cat "$state_file")" == "online" ]]; then
        echo "    -> Offlining memory block at $(dirname "$state_file")"
        echo offline > "$state_file"
      fi
    done
    echo "  -> Memory offlining for node $NODE_TO_DISABLE complete."
  fi
fi

# --- Step 2: Enable Memory Blocks ---
if [ -n "$PCI_ENABLE" ]; then
  echo
  echo "[Step 2] Processing enable request for '$PCI_ENABLE'..."
  NODE_TO_ENABLE=$(get_numa_node_from_pci "$PCI_ENABLE")

  if [ "$NODE_TO_ENABLE" == "-1" ]; then
      echo "  -> ERROR: Could not find a NUMA node associated with PCI address $PCI_ENABLE. Cannot proceed."
      exit 1
  fi

  echo "  -> Found NUMA node $NODE_TO_ENABLE. Onlining ALL memory blocks on this node."
  NODE_PATH="/sys/devices/system/node/node${NODE_TO_ENABLE}"
  find "$NODE_PATH" -type f -name "state" -path "*/memory*/state" | while read -r state_file; do
    if [[ "$(cat "$state_file")" == "offline" ]]; then
      echo "    -> Onlining memory block at $(dirname "$state_file")"
      echo online > "$state_file"
    fi
  done
  echo "  -> Memory onlining for node $NODE_TO_ENABLE complete."
fi

# --- Step 3: Final Verification ---

echo # Blank line
echo "[Step 3] Verification. Displaying final system memory state:"
echo "------------------------------------------------------"
echo ">>> numactl --hardware"
numactl --hardware
echo "------------------------------------------------------"
echo ">>> free -h"
free -h
echo "------------------------------------------------------"

echo
echo "Script finished."


