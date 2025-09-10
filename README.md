# Performance Profiling Demo with C++

This project demonstrates the usage of `perf record`, `perf report`, and flamegraph generation for analyzing the performance of a multi-threaded and multi-process C++ application.

## Overview

The demo program creates various types of workloads to showcase different performance profiling scenarios:

- **Multi-threading**: CPU-intensive, memory-intensive, and I/O-intensive threads
- **Multi-processing**: Fork-based parallel processing with different workload types
- **Recursive functions**: Deep call stacks for flamegraph demonstration
- **Mixed workloads**: Combination of different performance characteristics

## Prerequisites

### Required Tools

1. **perf**: Linux performance profiler
   ```bash
   sudo apt-get install linux-tools-generic linux-tools-$(uname -r)
   ```

2. **g++**: C++ compiler with C++17 support
   ```bash
   sudo apt-get install build-essential
   ```

3. **FlameGraph tools** (optional, for flamegraph generation):
   ```bash
   # Option 1: Use the Makefile target
   make install-flamegraph
   
   # Option 2: Manual installation
   git clone https://github.com/brendangregg/FlameGraph.git
   sudo mv FlameGraph /opt/FlameGraph
   sudo chmod +x /opt/FlameGraph/*.pl
   ```

### System Configuration

For optimal profiling results, you may need to adjust system settings:

```bash
# Allow non-root users to run perf (optional)
echo 'kernel.perf_event_paranoid = 1' | sudo tee -a /etc/sysctl.conf
echo 'kernel.kptr_restrict = 0' | sudo tee -a /etc/sysctl.conf
sudo sysctl -p

# Increase sample rate limit (optional)
echo 'kernel.perf_event_max_sample_rate = 100000' | sudo tee -a /etc/sysctl.conf
```

## Quick Start

### 1. Build and Run

```bash
# Build the program
make

# Run the program normally
make run

# Or run directly
./perf_demo
```

### 2. Complete Profiling Workflow

#### With Root/Sudo Access
```bash
# Run complete profiling workflow (recommended for first-time users)
./profile.sh all

# This will:
# - Build the program
# - Run basic profiling with perf record
# - Run advanced profiling with multiple events
# - Generate text reports
# - Generate flamegraphs (if tools available)
# - Show performance statistics
```

#### Without Root Access (Recommended)
```bash
# Run no-root profiling workflow
./profile_noroot.sh all

# Or specific commands:
./profile_noroot.sh basic      # Basic profiling
./profile_noroot.sh stat       # Performance counters only
./profile_noroot.sh flamegraph # Generate flamegraphs
```

### 3. Analyze Results

#### With Root Access
```bash
# Run comprehensive analysis
./analyze.sh all

# Or run specific analyses
./analyze.sh basic
./analyze.sh advanced
./analyze.sh threading
```

#### Without Root Access
```bash
# Run no-root analysis
./analyze_noroot.sh all

# Or specific analyses
./analyze_noroot.sh basic
./analyze_noroot.sh summary
./analyze_noroot.sh flamegraph
```

## Detailed Usage

### Manual Profiling Steps

#### Basic Profiling
```bash
# Record with call graph information
sudo perf record -g --call-graph dwarf -F 99 ./perf_demo

# Generate text report
sudo perf report --stdio > perf_report.txt

# View interactive report
sudo perf report
```

#### Advanced Profiling
```bash
# Record multiple events
sudo perf record -g --call-graph dwarf -F 99 \
    -e cycles,instructions,cache-misses,context-switches \
    ./perf_demo

# Generate event-specific reports
sudo perf report --event=cycles
sudo perf report --event=cache-misses
```

#### Flamegraph Generation
```bash
# Generate flamegraph (requires FlameGraph tools)
sudo perf script | \
    /opt/FlameGraph/stackcollapse-perf.pl | \
    /opt/FlameGraph/flamegraph.pl > flamegraph.svg

# View in browser
firefox flamegraph.svg
```

### Using the Scripts

#### profile.sh Commands (Requires Root/Sudo)
```bash
./profile.sh basic      # Basic profiling only
./profile.sh advanced   # Advanced profiling only
./profile.sh flamegraph # Generate flamegraphs from existing data
./profile.sh stat       # Show performance statistics
./profile.sh all        # Complete workflow (default)
./profile.sh help       # Show help
```

#### profile_noroot.sh Commands (No Root Required)
```bash
./profile_noroot.sh basic      # Basic profiling with call graphs
./profile_noroot.sh simple     # Simplified profiling with basic events
./profile_noroot.sh flamegraph # Generate flamegraphs from existing data
./profile_noroot.sh stat       # Show performance statistics
./profile_noroot.sh install-flamegraph # Install FlameGraph tools locally
./profile_noroot.sh all        # Complete workflow (default)
./profile_noroot.sh alternatives # Show alternative profiling methods
./profile_noroot.sh help       # Show help
```

#### analyze.sh Commands (Requires Root/Sudo)
```bash
./analyze.sh basic       # Analyze basic profiling data
./analyze.sh advanced    # Analyze advanced profiling data
./analyze.sh threading   # Analyze threading/process behavior
./analyze.sh summary     # Generate performance summary
./analyze.sh flamegraph  # Show flamegraph information
./analyze.sh interactive # Show interactive commands
./analyze.sh compare     # Compare different runs
./analyze.sh all         # Run all analyses (default)
```

#### analyze_noroot.sh Commands (No Root Required)
```bash
./analyze_noroot.sh basic       # Analyze basic profiling data
./analyze_noroot.sh alternatives # Analyze with alternative methods
./analyze_noroot.sh threading   # Analyze threading/process behavior
./analyze_noroot.sh summary     # Generate performance summary
./analyze_noroot.sh flamegraph  # Show flamegraph information
./analyze_noroot.sh interactive # Show interactive commands
./analyze_noroot.sh compare     # Compare different runs
./analyze_noroot.sh system      # Show system information
./analyze_noroot.sh all         # Run all analyses (default)
```

### Makefile Targets

```bash
make                    # Build the program
make debug             # Build with debug symbols
make release           # Build optimized version
make clean             # Clean build artifacts
make run               # Run the program
make profile           # Run perf record
make report            # Show perf report
make flamegraph        # Generate flamegraph
make install-flamegraph # Install FlameGraph tools
make check-perf        # Check if perf is available
make full-profile      # Complete profiling workflow
make help              # Show available targets
```

## Understanding the Output

### Program Output
The demo program will show:
- Process ID and hardware concurrency
- Progress of different workload types
- Execution time and global counter values

### Perf Reports
- **Overhead**: Percentage of samples in each function
- **Samples**: Number of times the function was sampled
- **Command**: The executable name
- **Shared Object**: Library containing the function
- **Symbol**: Function name

### Flamegraphs
- **Width**: Proportional to time spent in function
- **Height**: Call stack depth
- **Color**: Different colors for different code paths
- **Interactive**: Click to zoom, hover for details

## Example Analysis Workflow

1. **Run the complete profiling**:
   ```bash
   ./profile.sh all
   ```

2. **Examine the basic report**:
   ```bash
   cat perf_report_basic.txt | head -20
   ```

3. **Look at the flamegraph**:
   ```bash
   firefox flamegraph_basic.svg
   ```

4. **Analyze threading behavior**:
   ```bash
   ./analyze.sh threading
   ```

5. **Interactive exploration**:
   ```bash
   sudo perf report  # Use arrow keys, Enter to expand, 'a' to annotate
   ```

## Performance Insights

The demo program is designed to show:

### CPU-Intensive Functions
- Mathematical calculations (sin, cos, sqrt, log, exp, pow)
- Recursive fibonacci computation
- Shows up prominently in CPU cycle analysis

### Memory-Intensive Functions
- Large array allocations and manipulations
- Sorting operations
- Cache miss patterns

### I/O-Intensive Functions
- File read/write operations
- System call overhead
- Context switching patterns

### Threading Overhead
- Thread creation and synchronization
- Mutex contention
- Atomic operations

## Troubleshooting

### Common Issues

1. **Permission denied**:
   ```bash
   # Run with sudo or adjust perf_event_paranoid
   sudo ./profile.sh
   ```

2. **No call graph data**:
   ```bash
   # Ensure debug symbols are available
   make debug
   ./profile.sh basic
   ```

3. **FlameGraph tools not found**:
   ```bash
   make install-flamegraph
   ```

4. **Low sample count**:
   ```bash
   # Increase sampling frequency
   sudo perf record -F 999 ./perf_demo
   ```

### Debugging Tips

- Use `make debug` for better symbol resolution
- Check `dmesg` for perf-related kernel messages
- Verify perf is working: `perf stat ls`
- Ensure program runs long enough for meaningful samples

## Advanced Usage

### Custom Event Recording
```bash
# Record specific hardware events
sudo perf record -e cpu-cycles,page-faults,branch-misses ./perf_demo

# Record software events
sudo perf record -e context-switches,cpu-migrations ./perf_demo

# Record with higher frequency
sudo perf record -F 999 ./perf_demo
```

### Filtering and Analysis
```bash
# Filter by process/thread
sudo perf report --pid=1234
sudo perf report --tid=5678

# Filter by time range
sudo perf report --time=10.5,15.2

# Show only specific functions
sudo perf report --symbol=cpu_intensive_task
```

### Scripting and Automation
```bash
# Extract raw data for custom analysis
sudo perf script > raw_perf_data.txt

# Generate custom reports
sudo perf report --sort=comm,dso,symbol --stdio
```

## Files Generated

After running the profiling workflow, you'll find:

- `perf.data*` - Raw perf data files
- `perf_report_*.txt` - Text-based analysis reports
- `flamegraph_*.svg` - Interactive flamegraph visualizations
- `perf_annotate.txt` - Annotated source/assembly code
- `temp_file_*.txt` - Temporary files (cleaned up automatically)

## Learning Resources

- [Linux perf wiki](https://perf.wiki.kernel.org/)
- [Brendan Gregg's perf examples](http://www.brendangregg.com/perf.html)
- [FlameGraph documentation](https://github.com/brendangregg/FlameGraph)
- [Intel optimization manual](https://software.intel.com/content/www/us/en/develop/articles/intel-64-and-ia-32-architectures-optimization-reference-manual.html)

## License

This project is provided as-is for educational and demonstration purposes.
