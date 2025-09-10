#!/bin/bash

# Performance profiling script for the C++ demo (no root required)
# Demonstrates various perf commands and flamegraph generation without sudo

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

# Check if perf is installed
check_perf() {
    if ! command -v perf &> /dev/null; then
        print_error "perf is not installed!"
        print_info "Ask your system administrator to install: linux-tools-generic linux-tools-$(uname -r)"
        exit 1
    fi
    print_success "perf is available"
}

# Check perf permissions
check_perf_permissions() {
    print_info "Checking perf permissions..."
    
    # Check perf_event_paranoid setting
    local paranoid_level=$(cat /proc/sys/kernel/perf_event_paranoid 2>/dev/null || echo "unknown")
    print_info "Current perf_event_paranoid level: $paranoid_level"
    
    case $paranoid_level in
        "-1")
            print_success "Full access - can profile kernel and all processes"
            ;;
        "0")
            print_success "Good access - can profile kernel for own processes"
            ;;
        "1")
            print_warning "Limited access - can profile own processes only"
            print_info "This is sufficient for this demo"
            ;;
        "2"|"3"|"4")
            print_warning "Very limited access - may have issues with call graphs"
            print_info "Will try to run anyway with available features"
            ;;
        *)
            print_warning "Unknown paranoid level - will attempt to run"
            ;;
    esac
    
    # Test if we can actually record
    print_info "Testing perf record capability..."
    if perf record -o test.data -e cycles sleep 0.1 2>/dev/null; then
        print_success "perf record works!"
        rm -f test.data
    else
        print_error "perf record failed. You may need to:"
        echo "  1. Ask admin to lower perf_event_paranoid: echo 1 | sudo tee /proc/sys/kernel/perf_event_paranoid"
        echo "  2. Or add yourself to perf_users group if it exists"
        echo "  3. Or use 'perf stat' for basic performance counters only"
        return 1
    fi
}

# Check if flamegraph tools are available
check_flamegraph() {
    if [ -d "/opt/FlameGraph" ]; then
        print_success "FlameGraph tools found at /opt/FlameGraph"
        FLAMEGRAPH_PATH="/opt/FlameGraph"
    elif [ -d "./FlameGraph" ]; then
        print_success "FlameGraph tools found at ./FlameGraph"
        FLAMEGRAPH_PATH="./FlameGraph"
    elif [ -d "$HOME/FlameGraph" ]; then
        print_success "FlameGraph tools found at $HOME/FlameGraph"
        FLAMEGRAPH_PATH="$HOME/FlameGraph"
    else
        print_warning "FlameGraph tools not found"
        print_info "You can install them with: git clone https://github.com/brendangregg/FlameGraph.git"
        FLAMEGRAPH_PATH=""
    fi
}

# Install flamegraph tools locally
install_flamegraph_local() {
    if [ -d "./FlameGraph" ]; then
        print_info "FlameGraph already exists locally"
        return
    fi
    
    print_info "Installing FlameGraph tools locally..."
    if command -v git &> /dev/null; then
        git clone https://github.com/brendangregg/FlameGraph.git
        chmod +x FlameGraph/*.pl
        print_success "FlameGraph tools installed to ./FlameGraph"
        FLAMEGRAPH_PATH="./FlameGraph"
    else
        print_error "git not available for installing FlameGraph tools"
        print_info "You can download manually from: https://github.com/brendangregg/FlameGraph"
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

# Basic perf record with call graph (no sudo)
basic_profiling() {
    print_info "Starting basic profiling with call graph..."
    
    # Remove old data
    rm -f perf.data*
    
    # Try different recording options based on permissions
    print_info "Attempting perf record with call graph..."
    
    # Try with dwarf call graph first
    if perf record -g --call-graph dwarf -F 99 -o perf.data.basic ./perf_demo 2>/dev/null; then
        print_success "Basic profiling with dwarf call graph completed"
        mv perf.data.basic perf.data
    elif perf record -g --call-graph fp -F 99 -o perf.data.basic ./perf_demo 2>/dev/null; then
        print_success "Basic profiling with frame pointer call graph completed"
        mv perf.data.basic perf.data
    elif perf record -g -F 99 -o perf.data.basic ./perf_demo 2>/dev/null; then
        print_success "Basic profiling with simple call graph completed"
        mv perf.data.basic perf.data
    elif perf record -F 99 -o perf.data.basic ./perf_demo 2>/dev/null; then
        print_warning "Basic profiling without call graph completed (limited permissions)"
        mv perf.data.basic perf.data
    else
        print_error "perf record failed - insufficient permissions"
        return 1
    fi
}

# Simplified profiling with available events
simple_profiling() {
    print_info "Starting simplified profiling with available events..."
    
    # Remove old data
    rm -f perf.data.simple*
    
    # Record with basic events that usually work without root
    print_info "Recording basic CPU events..."
    if perf record -F 99 -e cycles,instructions -o perf.data.simple ./perf_demo 2>/dev/null; then
        print_success "Simple profiling completed - perf.data.simple generated"
    else
        print_warning "Simple profiling with events failed, trying minimal recording..."
        if perf record -F 99 -o perf.data.simple ./perf_demo 2>/dev/null; then
            print_success "Minimal profiling completed"
        else
            print_error "All profiling attempts failed"
            return 1
        fi
    fi
}

# Generate various perf reports (no sudo needed)
generate_reports() {
    print_info "Generating various perf reports..."
    
    # Basic report
    if [ -f "perf.data" ]; then
        print_info "Generating basic report..."
        perf report --stdio -i perf.data > perf_report_basic.txt 2>/dev/null || \
        perf report --stdio -i perf.data --no-children > perf_report_basic.txt 2>/dev/null || \
        echo "Could not generate detailed report - limited symbols" > perf_report_basic.txt
        print_success "Basic report saved to perf_report_basic.txt"
    fi
    
    # Simple report
    if [ -f "perf.data.simple" ]; then
        print_info "Generating simple report..."
        perf report --stdio -i perf.data.simple > perf_report_simple.txt 2>/dev/null || \
        echo "Could not generate simple report" > perf_report_simple.txt
        print_success "Simple report saved to perf_report_simple.txt"
    fi
    
    # Generate top functions report
    if [ -f "perf.data" ]; then
        print_info "Generating top functions report..."
        perf report --stdio -i perf.data --sort=cpu --no-children | head -20 > perf_top_functions.txt 2>/dev/null || \
        echo "Could not generate top functions report" > perf_top_functions.txt
        print_success "Top functions report saved to perf_top_functions.txt"
    fi
}

# Generate flamegraphs (no sudo needed)
generate_flamegraphs() {
    if [ -z "$FLAMEGRAPH_PATH" ]; then
        print_warning "FlameGraph tools not available, skipping flamegraph generation"
        print_info "Install with: git clone https://github.com/brendangregg/FlameGraph.git"
        return
    fi
    
    print_info "Generating flamegraphs..."
    
    # Basic flamegraph
    if [ -f "perf.data" ]; then
        print_info "Generating basic flamegraph..."
        if perf script -i perf.data 2>/dev/null | \
            $FLAMEGRAPH_PATH/stackcollapse-perf.pl | \
            $FLAMEGRAPH_PATH/flamegraph.pl > flamegraph_basic.svg; then
            print_success "Basic flamegraph saved to flamegraph_basic.svg"
        else
            print_warning "Could not generate basic flamegraph"
        fi
    fi
    
    # Simple flamegraph
    if [ -f "perf.data.simple" ]; then
        print_info "Generating simple flamegraph..."
        if perf script -i perf.data.simple 2>/dev/null | \
            $FLAMEGRAPH_PATH/stackcollapse-perf.pl | \
            $FLAMEGRAPH_PATH/flamegraph.pl --title="Simple Profiling Flamegraph" > flamegraph_simple.svg; then
            print_success "Simple flamegraph saved to flamegraph_simple.svg"
        else
            print_warning "Could not generate simple flamegraph"
        fi
    fi
}

# Show perf stat information (works without root)
show_perf_stat() {
    print_info "Running perf stat for performance counters..."
    
    print_info "Basic performance counters (this should work without root):"
    if perf stat ./perf_demo 2>&1; then
        print_success "perf stat completed successfully"
    else
        print_warning "perf stat had issues but may have provided some data"
    fi
}

# Show system information
show_system_info() {
    print_info "System Information:"
    echo "CPU: $(grep 'model name' /proc/cpuinfo | head -1 | cut -d: -f2 | sed 's/^ *//')"
    echo "Cores: $(nproc)"
    echo "Architecture: $(uname -m)"
    echo "Kernel: $(uname -r)"
    echo "Perf version: $(perf --version 2>/dev/null || echo 'unknown')"
    echo "Perf event paranoid: $(cat /proc/sys/kernel/perf_event_paranoid 2>/dev/null || echo 'unknown')"
}

# Cleanup function
cleanup() {
    print_info "Cleaning up temporary files..."
    rm -f temp_file_*.txt test.data
    print_success "Cleanup completed"
}

# Show available alternatives when root is not available
show_alternatives() {
    print_info "Alternative profiling methods without root:"
    echo ""
    echo "1. perf stat - Basic performance counters (usually works)"
    echo "   perf stat ./perf_demo"
    echo ""
    echo "2. time command - Basic timing information"
    echo "   time ./perf_demo"
    echo ""
    echo "3. gprof - Compile-time profiling (add -pg flag)"
    echo "   g++ -pg -o perf_demo main.cpp && ./perf_demo && gprof perf_demo"
    echo ""
    echo "4. Valgrind - Memory and performance analysis"
    echo "   valgrind --tool=callgrind ./perf_demo"
    echo ""
    echo "5. Built-in timing - The program already shows execution time"
    echo ""
}

# Main execution
main() {
    print_info "Performance Profiling Demo Script (No Root Required)"
    print_info "=================================================="
    
    show_system_info
    echo ""
    
    check_perf
    
    if ! check_perf_permissions; then
        print_warning "Limited perf access detected"
        show_alternatives
        case "${1:-stat}" in
            "stat")
                build_program
                show_perf_stat
                ;;
            "help"|*)
                echo ""
                echo "Usage: $0 [stat|alternatives|help]"
                echo ""
                echo "Commands for limited access:"
                echo "  stat        - Run perf stat (basic counters)"
                echo "  alternatives- Show alternative profiling methods"
                echo "  help        - Show this help"
                ;;
        esac
        return
    fi
    
    check_flamegraph
    build_program
    
    case "${1:-basic}" in
        "basic")
            basic_profiling
            generate_reports
            ;;
        "simple")
            simple_profiling
            generate_reports
            ;;
        "flamegraph")
            if [ -f "perf.data" ] || [ -f "perf.data.simple" ]; then
                generate_flamegraphs
            else
                print_error "No perf.data found. Run profiling first."
                exit 1
            fi
            ;;
        "install-flamegraph")
            install_flamegraph_local
            ;;
        "stat")
            show_perf_stat
            ;;
        "all")
            basic_profiling
            simple_profiling
            generate_reports
            generate_flamegraphs
            show_perf_stat
            ;;
        "alternatives")
            show_alternatives
            ;;
        "help")
            echo "Usage: $0 [basic|simple|flamegraph|install-flamegraph|stat|all|alternatives|help]"
            echo ""
            echo "Commands:"
            echo "  basic     - Basic profiling with call graphs (if permissions allow)"
            echo "  simple    - Simplified profiling with basic events"
            echo "  flamegraph- Generate flamegraphs from existing data"
            echo "  install-flamegraph - Install FlameGraph tools locally"
            echo "  stat      - Show performance statistics (works without root)"
            echo "  all       - Run complete profiling workflow"
            echo "  alternatives - Show alternative profiling methods"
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
    ls -la *.txt *.svg *.data* 2>/dev/null | grep -v "^total" || true
}

# Run main function with all arguments
main "$@"
