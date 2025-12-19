import sys
import re

def get_stats(filename):
    pre_copy = 0
    downtime = 0
    post_copy = 0
    
    try:
        with open(filename, 'r') as f:
            for line in f:
                # Regex to find the number in the line
                match = re.search(r'(\d+)', line)
                if not match: continue
                val = int(match.group(1))

                if "pre-copy duration:" in line:
                    pre_copy = val
                elif "vm downtime:" in line:
                    downtime = val
                elif "post-copy duration:" in line:
                    post_copy = val
        
        # Calculate Total Migration Time
        total_mig = pre_copy + post_copy + downtime
        return downtime, total_mig

    except Exception as e:
        return None, None

if __name__ == "__main__":
    files = sys.argv[1:]
    
    if not files:
        print("Usage: python extract_summary.py *.dat")
        sys.exit(1)

    # Print Table Header
    print(f"{'Filename':<35} | {'Downtime (s)':<15} | {'Migration Time (s)':<20}")
    print("-" * 76)

    # Process each file
    for filename in files:
        downtime_ns, mig_time_ns = get_stats(filename)
        
        if downtime_ns is not None:
            # Convert ns to seconds
            d_sec = downtime_ns / 1e9
            m_sec = mig_time_ns / 1e9
            
            # Print row
            print(f"{filename:<35} | {d_sec:<15.4f} | {m_sec:<20.4f}")
        else:
            print(f"{filename:<35} | {'ERROR':<15} | {'ERROR':<20}")

