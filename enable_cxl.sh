#!/bin/bash

# ==============================================================================
# Script: setup_cxl_memory.sh
# Description: This script automates the process of converting CXL/DAX devices
#              from 'devdax' mode to 'system-ram' mode and brings the newly
#              available memory online.
#
# WARNING: Reconfiguring a DAX device is a DESTRUCTIVE operation. Any data
#          on the device in devdax mode will be PERMANENTLY LOST.
#
# Requirements:
#   - bash
#   - daxctl (from the ndctl package)
#   - jq (for parsing JSON)
#   - Must be run with root privileges (e.g., using sudo).
# ==============================================================================

# Exit immediately if a command exits with a non-zero status.
set -e

# --- Sanity Checks ---

# 1. Check for root privileges
if [[ $EUID -ne 0 ]]; then
   echo "Error: This script must be run as root. Please use 'sudo'."
   exit 1
fi

# 2. Check for required commands
for cmd in daxctl jq; do
  if ! command -v $cmd &> /dev/null; then
    echo "Error: Required command '$cmd' is not installed."
    echo "Please install it to continue (e.g., 'sudo apt-get install ndctl jq' or 'sudo dnf install ndctl jq')."
    exit 1
  fi
done

echo "--- CXL/DAX Memory Setup Script ---"
echo -e "\033[1;31mWARNING: This script may reconfigure DAX devices, which is a DESTRUCTIVE operation.\033[0m"
echo "Any data on devices being changed from 'devdax' to 'system-ram' will be lost."
echo # Blank line for readability

# --- Step 1: Reconfigure devdax devices to system-ram ---

echo "[Step 1] Checking for devices in 'devdax' mode..."

# Get a list of devices that are currently in devdax mode by parsing the JSON output
# The result is stored in a bash array.
DEVICES_TO_RECONFIGURE=($(daxctl list --json | jq -r '.[] | select(.mode=="devdax") | .chardev'))

if [ ${#DEVICES_TO_RECONFIGURE[@]} -eq 0 ]; then
  echo "No devices found in 'devdax' mode. Skipping reconfiguration."
else
  echo "Found ${#DEVICES_TO_RECONFIGURE[@]} device(s) to reconfigure: ${DEVICES_TO_RECONFIGURE[*]}"
  for dev in "${DEVICES_TO_RECONFIGURE[@]}"; do
    echo "  -> Reconfiguring $dev to 'system-ram' mode..."
    daxctl reconfigure-device --mode=system-ram "$dev"
  done
  echo "Device reconfiguration complete."
fi

echo # Blank line

# --- Step 2: Bring offline memory online ---

echo "[Step 2] Checking for offline memory blocks..."

# Create a temporary file to safely store the list of offline memory block paths
OFFLINE_MEM_FILES=$(mktemp)
# The `|| true` prevents the script from exiting if grep finds no matches
grep -l offline /sys/devices/system/memory/memory*/state > "$OFFLINE_MEM_FILES" || true

# Check if the temporary file has content (i.e., if any offline blocks were found)
if [ ! -s "$OFFLINE_MEM_FILES" ]; then
  echo "No offline memory blocks found. All memory appears to be online."
else
  echo "Found offline memory blocks. Bringing them online..."
  # Read each line from the temp file and online the corresponding memory block
  while IFS= read -r state_file; do
    if [ -n "$state_file" ]; then # Ensure the line is not empty
      echo "  -> Onlining memory block at $(dirname "$state_file")"
      echo online > "$state_file"
    fi
  done < "$OFFLINE_MEM_FILES"
  echo "Memory onlining complete."
fi

# Clean up the temporary file
rm "$OFFLINE_MEM_FILES"

echo # Blank line

# --- Step 3: Final Verification ---

echo "[Step 3] Verification. Displaying final system memory state:"
echo "------------------------------------------------------"
echo ">>> numactl --hardware"
numactl --hardware
echo "------------------------------------------------------"
echo ">>> free -h"
free -h
echo "------------------------------------------------------"
echo ">>> daxctl list"
daxctl list
echo "------------------------------------------------------"

echo
echo "Script finished successfully. Your CXL memory should now be available as a NUMA node."

