#!/bin/bash

# Performance profiling script for the C++ demo
# Demonstrates various perf commands and flamegraph generation

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if running as root or with sudo
check_root() {
    if [[ $EUID -eq 0 ]]; then
        print_info "Running as root"
        SUDO=""
    else
        print_info "Running with sudo (will prompt for password if needed)"
        SUDO="sudo"
    fi
}

# Check if perf is installed
check_perf() {
    if ! command -v perf &> /dev/null; then
        print_error "perf is not installed!"
        print_info "Install with: sudo apt-get install linux-tools-generic linux-tools-$(uname -r)"
        exit 1
    fi
    print_success "perf is available"
}

# Check if flamegraph tools are available
check_flamegraph() {
    if [ -d "/opt/FlameGraph" ]; then
        print_success "FlameGraph tools found at /opt/FlameGraph"
        FLAMEGRAPH_PATH="/opt/FlameGraph"
    elif [ -d "./FlameGraph" ]; then
        print_success "FlameGraph tools found at ./FlameGraph"
        FLAMEGRAPH_PATH="./FlameGraph"
    else
        print_warning "FlameGraph tools not found"
        print_info "You can install them with: make install-flamegraph"
        print_info "Or manually: git clone https://github.com/brendangregg/FlameGraph.git"
        FLAMEGRAPH_PATH=""
    fi
}

# Build the program if needed
build_program() {
    if [ ! -f "perf_demo" ]; then
        print_info "Building the program..."
        make clean
        make
        print_success "Program built successfully"
    else
        print_info "Program already exists"
    fi
}

# Basic perf record with call graph
basic_profiling() {
    print_info "Starting basic profiling with call graph..."
    
    # Remove old data
    $SUDO rm -f perf.data*
    
    # Record with call graph information
    print_info "Running: perf record -g --call-graph dwarf -F 99 ./perf_demo"
    $SUDO perf record -g --call-graph dwarf -F 99 ./perf_demo
    
    print_success "Basic profiling completed - perf.data generated"
}

# Advanced perf record with multiple events
advanced_profiling() {
    print_info "Starting advanced profiling with multiple events..."
    
    # Remove old data
    $SUDO rm -f perf.data.advanced*
    
    # Record multiple events
    print_info "Recording CPU cycles, instructions, cache misses, and context switches..."
    $SUDO perf record -g --call-graph dwarf -F 99 \
        -e cycles,instructions,cache-misses,context-switches \
        -o perf.data.advanced \
        ./perf_demo
    
    print_success "Advanced profiling completed - perf.data.advanced generated"
}

# Generate various perf reports
generate_reports() {
    print_info "Generating various perf reports..."
    
    # Basic report
    if [ -f "perf.data" ]; then
        print_info "Generating basic report..."
        $SUDO perf report --stdio -i perf.data > perf_report_basic.txt
        print_success "Basic report saved to perf_report_basic.txt"
    fi
    
    # Advanced report
    if [ -f "perf.data.advanced" ]; then
        print_info "Generating advanced report..."
        $SUDO perf report --stdio -i perf.data.advanced > perf_report_advanced.txt
        print_success "Advanced report saved to perf_report_advanced.txt"
        
        # Generate report by event
        print_info "Generating per-event reports..."
        $SUDO perf report --stdio -i perf.data.advanced --event=cycles > perf_report_cycles.txt
        $SUDO perf report --stdio -i perf.data.advanced --event=cache-misses > perf_report_cache_misses.txt
        print_success "Per-event reports generated"
    fi
    
    # Generate annotated source code report (if available)
    if [ -f "perf.data" ]; then
        print_info "Generating annotated report..."
        $SUDO perf annotate --stdio > perf_annotate.txt 2>/dev/null || true
        if [ -s perf_annotate.txt ]; then
            print_success "Annotated report saved to perf_annotate.txt"
        else
            print_warning "Annotated report is empty (may need debug symbols)"
        fi
    fi
}

# Generate flamegraphs
generate_flamegraphs() {
    if [ -z "$FLAMEGRAPH_PATH" ]; then
        print_warning "FlameGraph tools not available, skipping flamegraph generation"
        return
    fi
    
    print_info "Generating flamegraphs..."
    
    # Basic flamegraph
    if [ -f "perf.data" ]; then
        print_info "Generating basic flamegraph..."
        $SUDO perf script -i perf.data | \
            $FLAMEGRAPH_PATH/stackcollapse-perf.pl | \
            $FLAMEGRAPH_PATH/flamegraph.pl > flamegraph_basic.svg
        print_success "Basic flamegraph saved to flamegraph_basic.svg"
    fi
    
    # Advanced flamegraph (cycles only)
    if [ -f "perf.data.advanced" ]; then
        print_info "Generating flamegraph for CPU cycles..."
        $SUDO perf script -i perf.data.advanced --event=cycles | \
            $FLAMEGRAPH_PATH/stackcollapse-perf.pl | \
            $FLAMEGRAPH_PATH/flamegraph.pl --title="CPU Cycles Flamegraph" > flamegraph_cycles.svg
        print_success "Cycles flamegraph saved to flamegraph_cycles.svg"
    fi
}

# Show perf stat information
show_perf_stat() {
    print_info "Running perf stat for performance counters..."
    
    print_info "Basic performance counters:"
    $SUDO perf stat ./perf_demo
    
    print_info "Detailed performance counters:"
    $SUDO perf stat -d ./perf_demo
}

# Cleanup function
cleanup() {
    print_info "Cleaning up temporary files..."
    rm -f temp_file_*.txt
    print_success "Cleanup completed"
}

# Main execution
main() {
    print_info "Performance Profiling Demo Script"
    print_info "=================================="
    
    check_root
    check_perf
    check_flamegraph
    build_program
    
    case "${1:-all}" in
        "basic")
            basic_profiling
            generate_reports
            ;;
        "advanced")
            advanced_profiling
            generate_reports
            ;;
        "flamegraph")
            if [ -f "perf.data" ]; then
                generate_flamegraphs
            else
                print_error "No perf.data found. Run profiling first."
                exit 1
            fi
            ;;
        "stat")
            show_perf_stat
            ;;
        "all")
            basic_profiling
            advanced_profiling
            generate_reports
            generate_flamegraphs
            show_perf_stat
            ;;
        "help")
            echo "Usage: $0 [basic|advanced|flamegraph|stat|all|help]"
            echo ""
            echo "Commands:"
            echo "  basic     - Basic profiling with call graphs"
            echo "  advanced  - Advanced profiling with multiple events"
            echo "  flamegraph- Generate flamegraphs from existing data"
            echo "  stat      - Show performance statistics"
            echo "  all       - Run complete profiling workflow (default)"
            echo "  help      - Show this help"
            exit 0
            ;;
        *)
            print_error "Unknown command: $1"
            print_info "Run '$0 help' for usage information"
            exit 1
            ;;
    esac
    
    cleanup
    
    print_success "Profiling workflow completed!"
    print_info "Generated files:"
    ls -la *.txt *.svg perf.data* 2>/dev/null | grep -v "^total" || true
}

# Run main function with all arguments
main "$@"
