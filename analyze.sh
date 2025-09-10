#!/bin/bash

# Analysis script for perf data
# Provides detailed analysis of profiling results

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

print_header() {
    echo -e "\n${CYAN}===========================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}===========================================${NC}"
}

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

# Check if perf data exists
check_data() {
    if [ ! -f "perf.data" ] && [ ! -f "perf.data.advanced" ]; then
        print_warning "No perf data files found. Run ./profile.sh first."
        exit 1
    fi
}

# Analyze basic performance data
analyze_basic() {
    if [ ! -f "perf.data" ]; then
        print_warning "perf.data not found, skipping basic analysis"
        return
    fi
    
    print_header "BASIC PERFORMANCE ANALYSIS"
    
    print_info "Top 10 functions by CPU usage:"
    sudo perf report --stdio -i perf.data --sort=cpu | head -20
    
    print_info "\nTop functions by sample count:"
    sudo perf report --stdio -i perf.data --sort=sample | head -15
    
    print_info "\nCall graph for top function:"
    sudo perf report --stdio -i perf.data -g --sort=cpu | head -30
}

# Analyze advanced performance data
analyze_advanced() {
    if [ ! -f "perf.data.advanced" ]; then
        print_warning "perf.data.advanced not found, skipping advanced analysis"
        return
    fi
    
    print_header "ADVANCED PERFORMANCE ANALYSIS"
    
    print_info "CPU Cycles Analysis:"
    sudo perf report --stdio -i perf.data.advanced --event=cycles --sort=cpu | head -15
    
    print_info "\nCache Miss Analysis:"
    sudo perf report --stdio -i perf.data.advanced --event=cache-misses --sort=cpu | head -15
    
    print_info "\nContext Switch Analysis:"
    sudo perf report --stdio -i perf.data.advanced --event=context-switches --sort=cpu | head -10
    
    print_info "\nInstructions vs Cycles (IPC Analysis):"
    sudo perf script -i perf.data.advanced | head -20
}

# Analyze threading and process behavior
analyze_threading() {
    print_header "THREADING AND PROCESS ANALYSIS"
    
    if [ -f "perf.data" ]; then
        print_info "Thread distribution:"
        sudo perf script -i perf.data | awk '{print $2}' | sort | uniq -c | sort -nr | head -10
        
        print_info "\nProcess distribution:"
        sudo perf script -i perf.data | awk '{print $1}' | sort | uniq -c | sort -nr | head -10
    fi
}

# Generate performance summary
generate_summary() {
    print_header "PERFORMANCE SUMMARY"
    
    if [ -f "perf_report_basic.txt" ]; then
        print_info "Top 5 hotspots from basic profiling:"
        grep -A 5 "# Overhead" perf_report_basic.txt | head -10 || true
    fi
    
    if [ -f "perf_report_advanced.txt" ]; then
        print_info "\nAdvanced profiling summary:"
        grep -A 3 "# Event count" perf_report_advanced.txt || true
    fi
    
    print_info "\nGenerated files:"
    ls -la *.txt *.svg perf.data* 2>/dev/null | grep -E '\.(txt|svg|data)' || true
}

# Show flamegraph information
show_flamegraph_info() {
    print_header "FLAMEGRAPH INFORMATION"
    
    if [ -f "flamegraph_basic.svg" ]; then
        print_success "Basic flamegraph available: flamegraph_basic.svg"
        print_info "View with: firefox flamegraph_basic.svg"
    fi
    
    if [ -f "flamegraph_cycles.svg" ]; then
        print_success "Cycles flamegraph available: flamegraph_cycles.svg"
        print_info "View with: firefox flamegraph_cycles.svg"
    fi
    
    if [ ! -f "flamegraph_basic.svg" ] && [ ! -f "flamegraph_cycles.svg" ]; then
        print_warning "No flamegraphs found. Generate with: ./profile.sh flamegraph"
    fi
}

# Interactive perf report
interactive_analysis() {
    print_header "INTERACTIVE ANALYSIS"
    
    echo "Available perf data files:"
    ls -la perf.data* 2>/dev/null || true
    
    echo -e "\nTo explore interactively, use:"
    if [ -f "perf.data" ]; then
        echo "  sudo perf report -i perf.data"
    fi
    if [ -f "perf.data.advanced" ]; then
        echo "  sudo perf report -i perf.data.advanced"
    fi
    
    echo -e "\nUseful perf report commands:"
    echo "  Enter - Expand/collapse"
    echo "  a     - Annotate (show assembly)"
    echo "  h     - Help"
    echo "  q     - Quit"
}

# Compare different runs (if multiple data files exist)
compare_runs() {
    print_header "PERFORMANCE COMPARISON"
    
    local data_files=($(ls perf.data* 2>/dev/null | head -2))
    
    if [ ${#data_files[@]} -lt 2 ]; then
        print_warning "Need at least 2 perf.data files for comparison"
        return
    fi
    
    print_info "Comparing ${data_files[0]} vs ${data_files[1]}:"
    
    echo "File sizes:"
    ls -lh "${data_files[@]}"
    
    echo -e "\nSample counts:"
    for file in "${data_files[@]}"; do
        echo -n "$file: "
        sudo perf script -i "$file" | wc -l
    done
}

# Main function
main() {
    print_info "Performance Analysis Script"
    print_info "==========================="
    
    check_data
    
    case "${1:-all}" in
        "basic")
            analyze_basic
            ;;
        "advanced")
            analyze_advanced
            ;;
        "threading")
            analyze_threading
            ;;
        "summary")
            generate_summary
            ;;
        "flamegraph")
            show_flamegraph_info
            ;;
        "interactive")
            interactive_analysis
            ;;
        "compare")
            compare_runs
            ;;
        "all")
            analyze_basic
            analyze_advanced
            analyze_threading
            generate_summary
            show_flamegraph_info
            interactive_analysis
            ;;
        "help")
            echo "Usage: $0 [basic|advanced|threading|summary|flamegraph|interactive|compare|all|help]"
            echo ""
            echo "Commands:"
            echo "  basic       - Analyze basic profiling data"
            echo "  advanced    - Analyze advanced profiling data"
            echo "  threading   - Analyze threading/process behavior"
            echo "  summary     - Generate performance summary"
            echo "  flamegraph  - Show flamegraph information"
            echo "  interactive - Show interactive analysis commands"
            echo "  compare     - Compare different profiling runs"
            echo "  all         - Run all analyses (default)"
            echo "  help        - Show this help"
            exit 0
            ;;
        *)
            echo "Unknown command: $1"
            echo "Run '$0 help' for usage information"
            exit 1
            ;;
    esac
    
    print_success "\nAnalysis completed!"
}

# Run main function
main "$@"
