#!/bin/bash

# Analysis script for perf data (no root required)
# Provides detailed analysis of profiling results without sudo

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

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if perf data exists
check_data() {
    local found_data=false
    
    if [ -f "perf.data" ]; then
        print_success "Found perf.data"
        found_data=true
    fi
    
    if [ -f "perf.data.simple" ]; then
        print_success "Found perf.data.simple"
        found_data=true
    fi
    
    if [ -f "perf.data.basic" ]; then
        print_success "Found perf.data.basic"
        found_data=true
    fi
    
    # Check for any perf.data files
    if ls perf.data* 1> /dev/null 2>&1; then
        found_data=true
    fi
    
    if [ "$found_data" = false ]; then
        print_warning "No perf data files found. Run ./profile_noroot.sh first."
        echo ""
        print_info "Available alternatives:"
        echo "  - Run: ./profile_noroot.sh stat (for basic performance counters)"
        echo "  - Run: make profile-gprof (for gprof profiling)"
        echo "  - Run: make profile-valgrind (for valgrind analysis)"
        exit 1
    fi
}

# Check perf permissions and capabilities
check_perf_access() {
    print_info "Checking perf access capabilities..."
    
    # Test if we can read perf data
    local can_read=false
    for data_file in perf.data*; do
        if [ -f "$data_file" ] && perf report --stdio -i "$data_file" --dry-run >/dev/null 2>&1; then
            can_read=true
            break
        fi
    done
    
    if [ "$can_read" = true ]; then
        print_success "Can read perf data files"
        return 0
    else
        print_warning "Limited access to perf data files"
        print_info "Will attempt analysis with available methods"
        return 1
    fi
}

# Analyze basic performance data
analyze_basic() {
    local data_file=""
    
    # Find the best data file to analyze
    if [ -f "perf.data" ]; then
        data_file="perf.data"
    elif [ -f "perf.data.basic" ]; then
        data_file="perf.data.basic"
    elif [ -f "perf.data.simple" ]; then
        data_file="perf.data.simple"
    else
        print_warning "No suitable perf data file found for basic analysis"
        return
    fi
    
    print_header "BASIC PERFORMANCE ANALYSIS ($data_file)"
    
    print_info "Attempting to generate basic performance report..."
    
    # Try different report methods
    if perf report --stdio -i "$data_file" --sort=cpu --no-children > temp_basic_report.txt 2>/dev/null; then
        print_success "Generated detailed report"
        echo "Top 10 functions by CPU usage:"
        head -20 temp_basic_report.txt | grep -v "^#" | head -10
    elif perf report --stdio -i "$data_file" --sort=overhead > temp_basic_report.txt 2>/dev/null; then
        print_success "Generated basic report"
        echo "Top functions by overhead:"
        head -15 temp_basic_report.txt | grep -v "^#"
    elif perf report --stdio -i "$data_file" > temp_basic_report.txt 2>/dev/null; then
        print_success "Generated simple report"
        echo "Performance report (first 15 lines):"
        head -15 temp_basic_report.txt
    else
        print_warning "Could not generate performance report"
        print_info "File info: $(ls -lh "$data_file" 2>/dev/null || echo 'File not accessible')"
    fi
    
    # Try to show sample information
    print_info "\nSample information:"
    if perf script -i "$data_file" | head -5 2>/dev/null; then
        local sample_count=$(perf script -i "$data_file" | wc -l 2>/dev/null || echo "unknown")
        echo "Total samples: $sample_count"
    else
        print_warning "Could not access sample data"
    fi
}

# Analyze with alternative methods when perf access is limited
analyze_alternatives() {
    print_header "ALTERNATIVE ANALYSIS METHODS"
    
    # Check for gprof output
    if [ -f "gmon.out" ]; then
        print_info "Found gprof data (gmon.out)"
        if command -v gprof >/dev/null 2>&1 && [ -f "perf_demo" ]; then
            echo "Top functions from gprof:"
            gprof perf_demo gmon.out | head -20 2>/dev/null || echo "Could not process gprof data"
        fi
    fi
    
    # Check for valgrind output
    if [ -f "callgrind.out" ] || ls callgrind.out.* 1> /dev/null 2>&1; then
        print_info "Found valgrind callgrind data"
        echo "Callgrind files:"
        ls -la callgrind.out* 2>/dev/null || true
        print_info "View with: kcachegrind callgrind.out.* (if kcachegrind is available)"
    fi
    
    # Show timing information from program output
    if [ -f "program_output.txt" ]; then
        print_info "Program timing information:"
        grep -i "time\|duration\|ms\|seconds" program_output.txt 2>/dev/null || echo "No timing info found"
    fi
    
    # Basic file analysis
    print_info "Available data files:"
    ls -la *.data* *.out *.txt *.svg 2>/dev/null | head -10 || echo "No analysis files found"
}

# Analyze threading and process behavior (simplified)
analyze_threading() {
    print_header "THREADING AND PROCESS ANALYSIS"
    
    local data_file=""
    if [ -f "perf.data" ]; then
        data_file="perf.data"
    elif [ -f "perf.data.simple" ]; then
        data_file="perf.data.simple"
    else
        print_warning "No perf data file available for threading analysis"
        return
    fi
    
    print_info "Analyzing threading behavior from $data_file..."
    
    if perf script -i "$data_file" 2>/dev/null | head -50 > temp_script.txt; then
        print_info "Process/Thread distribution:"
        awk '{print $1 " " $2}' temp_script.txt | sort | uniq -c | sort -nr | head -10 2>/dev/null || \
        echo "Could not analyze thread distribution"
        
        print_info "\nSample of perf script output:"
        head -10 temp_script.txt 2>/dev/null || echo "No script data available"
        
        rm -f temp_script.txt
    else
        print_warning "Could not extract threading information"
        print_info "This may be due to limited perf access permissions"
    fi
}

# Generate performance summary
generate_summary() {
    print_header "PERFORMANCE SUMMARY"
    
    # Summarize available reports
    print_info "Available analysis files:"
    
    if [ -f "perf_report_basic.txt" ]; then
        print_success "Basic perf report available"
        echo "Top hotspots from basic profiling:"
        grep -A 5 "Overhead" perf_report_basic.txt 2>/dev/null | head -10 || \
        head -10 perf_report_basic.txt 2>/dev/null || echo "Could not read report"
    fi
    
    if [ -f "perf_report_simple.txt" ]; then
        print_success "Simple perf report available"
        echo "Summary from simple profiling:"
        head -10 perf_report_simple.txt 2>/dev/null || echo "Could not read report"
    fi
    
    if [ -f "gprof_report.txt" ]; then
        print_success "gprof report available"
        echo "Top functions from gprof:"
        grep -A 10 "index" gprof_report.txt 2>/dev/null | head -15 || \
        head -15 gprof_report.txt 2>/dev/null || echo "Could not read gprof report"
    fi
    
    # Show program execution summary
    print_info "\nProgram execution characteristics:"
    echo "Executable: $(ls -lh perf_demo 2>/dev/null || echo 'Not found')"
    echo "Build type: $(file perf_demo 2>/dev/null | cut -d: -f2 || echo 'Unknown')"
    
    print_info "\nGenerated files:"
    ls -la *.txt *.svg *.data* *.out 2>/dev/null | head -10 || echo "No analysis files found"
}

# Show flamegraph information
show_flamegraph_info() {
    print_header "FLAMEGRAPH INFORMATION"
    
    local found_flamegraph=false
    
    if [ -f "flamegraph_basic.svg" ]; then
        print_success "Basic flamegraph available: flamegraph_basic.svg"
        local size=$(ls -lh flamegraph_basic.svg | awk '{print $5}')
        echo "Size: $size"
        found_flamegraph=true
    fi
    
    if [ -f "flamegraph_simple.svg" ]; then
        print_success "Simple flamegraph available: flamegraph_simple.svg"
        local size=$(ls -lh flamegraph_simple.svg | awk '{print $5}')
        echo "Size: $size"
        found_flamegraph=true
    fi
    
    # Check for any flamegraph files
    if ls flamegraph*.svg 1> /dev/null 2>&1; then
        found_flamegraph=true
        echo "All flamegraph files:"
        ls -la flamegraph*.svg
    fi
    
    if [ "$found_flamegraph" = true ]; then
        print_info "View flamegraphs with:"
        echo "  firefox flamegraph_*.svg"
        echo "  chromium flamegraph_*.svg"
        echo "  Or any web browser"
        
        print_info "Flamegraph tips:"
        echo "  - Width represents time spent in function"
        echo "  - Height represents call stack depth"
        echo "  - Click to zoom in, right-click to zoom out"
        echo "  - Hover for details"
    else
        print_warning "No flamegraphs found"
        print_info "Generate with: ./profile_noroot.sh flamegraph"
        print_info "Or install FlameGraph tools: ./profile_noroot.sh install-flamegraph"
    fi
}

# Interactive analysis suggestions
interactive_analysis() {
    print_header "INTERACTIVE ANALYSIS SUGGESTIONS"
    
    echo "Available perf data files:"
    ls -la perf.data* 2>/dev/null || echo "No perf.data files found"
    
    print_info "Interactive commands you can try:"
    
    # Check what works
    if perf report --help >/dev/null 2>&1; then
        echo "1. Interactive perf report:"
        for data_file in perf.data*; do
            if [ -f "$data_file" ]; then
                echo "   perf report -i $data_file"
            fi
        done
        echo "   (Use arrow keys, Enter to expand, 'a' to annotate, 'h' for help, 'q' to quit)"
    fi
    
    if command -v gprof >/dev/null 2>&1 && [ -f "gmon.out" ]; then
        echo ""
        echo "2. gprof analysis:"
        echo "   gprof perf_demo gmon.out | less"
    fi
    
    if ls callgrind.out* 1> /dev/null 2>&1; then
        echo ""
        echo "3. Valgrind callgrind visualization:"
        if command -v kcachegrind >/dev/null 2>&1; then
            echo "   kcachegrind callgrind.out.*"
        else
            echo "   Install kcachegrind: sudo apt-get install kcachegrind"
        fi
    fi
    
    echo ""
    echo "4. Manual data exploration:"
    echo "   perf script -i perf.data | less  (view raw samples)"
    echo "   perf stat ./perf_demo             (basic counters)"
    
    print_info "Troubleshooting:"
    echo "  - If perf reports are empty, try running with debug build: make debug"
    echo "  - For better symbols, install debug packages for your system libraries"
    echo "  - Some features may require adjusting /proc/sys/kernel/perf_event_paranoid"
}

# Compare different runs (if multiple data files exist)
compare_runs() {
    print_header "PERFORMANCE COMPARISON"
    
    local data_files=($(ls perf.data* 2>/dev/null | head -3))
    
    if [ ${#data_files[@]} -lt 2 ]; then
        print_warning "Need at least 2 perf.data files for comparison"
        print_info "Available files:"
        ls -la *.data* *.out *.txt 2>/dev/null || echo "No data files found"
        return
    fi
    
    print_info "Comparing data files:"
    
    echo "File information:"
    for file in "${data_files[@]}"; do
        if [ -f "$file" ]; then
            echo "  $file: $(ls -lh "$file" | awk '{print $5}') ($(stat -c%y "$file" | cut -d. -f1))"
        fi
    done
    
    echo ""
    echo "Sample counts:"
    for file in "${data_files[@]}"; do
        if [ -f "$file" ]; then
            local count=$(perf script -i "$file" 2>/dev/null | wc -l || echo "unknown")
            echo "  $file: $count samples"
        fi
    done
    
    # Try to show basic comparison
    if [ ${#data_files[@]} -ge 2 ]; then
        echo ""
        print_info "Basic comparison between ${data_files[0]} and ${data_files[1]}:"
        
        # Compare top functions if possible
        if perf report --stdio -i "${data_files[0]}" --sort=cpu --no-children 2>/dev/null | head -5 > temp_comp1.txt && \
           perf report --stdio -i "${data_files[1]}" --sort=cpu --no-children 2>/dev/null | head -5 > temp_comp2.txt; then
            echo "Top functions in ${data_files[0]}:"
            grep -v "^#" temp_comp1.txt | head -3 2>/dev/null || echo "No data"
            echo ""
            echo "Top functions in ${data_files[1]}:"
            grep -v "^#" temp_comp2.txt | head -3 2>/dev/null || echo "No data"
            
            rm -f temp_comp1.txt temp_comp2.txt
        else
            print_warning "Could not generate detailed comparison"
        fi
    fi
}

# Show system and build information
show_system_info() {
    print_header "SYSTEM AND BUILD INFORMATION"
    
    echo "System:"
    echo "  CPU: $(grep 'model name' /proc/cpuinfo | head -1 | cut -d: -f2 | sed 's/^ *//' 2>/dev/null || echo 'Unknown')"
    echo "  Cores: $(nproc 2>/dev/null || echo 'Unknown')"
    echo "  Architecture: $(uname -m 2>/dev/null || echo 'Unknown')"
    echo "  Kernel: $(uname -r 2>/dev/null || echo 'Unknown')"
    
    echo ""
    echo "Tools:"
    echo "  Perf: $(perf --version 2>/dev/null || echo 'Not available')"
    echo "  GCC: $(gcc --version 2>/dev/null | head -1 || echo 'Not available')"
    echo "  Gprof: $(command -v gprof >/dev/null 2>&1 && echo 'Available' || echo 'Not available')"
    echo "  Valgrind: $(command -v valgrind >/dev/null 2>&1 && echo 'Available' || echo 'Not available')"
    
    echo ""
    echo "Permissions:"
    echo "  Perf event paranoid: $(cat /proc/sys/kernel/perf_event_paranoid 2>/dev/null || echo 'Unknown')"
    echo "  Can run perf: $(perf stat sleep 0.1 >/dev/null 2>&1 && echo 'Yes' || echo 'Limited/No')"
    
    if [ -f "perf_demo" ]; then
        echo ""
        echo "Executable:"
        echo "  Size: $(ls -lh perf_demo | awk '{print $5}')"
        echo "  Type: $(file perf_demo | cut -d: -f2- | sed 's/^ *//')"
        echo "  Debug info: $(objdump -h perf_demo 2>/dev/null | grep -q debug && echo 'Yes' || echo 'No/Limited')"
    fi
}

# Main function
main() {
    print_info "Performance Analysis Script (No Root Required)"
    print_info "=============================================="
    
    case "${1:-all}" in
        "basic")
            check_data
            check_perf_access
            analyze_basic
            ;;
        "alternatives")
            analyze_alternatives
            ;;
        "threading")
            check_data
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
        "system")
            show_system_info
            ;;
        "all")
            show_system_info
            check_data
            if check_perf_access; then
                analyze_basic
                analyze_threading
            else
                print_warning "Limited perf access - using alternative methods"
                analyze_alternatives
            fi
            generate_summary
            show_flamegraph_info
            interactive_analysis
            ;;
        "help")
            echo "Usage: $0 [basic|alternatives|threading|summary|flamegraph|interactive|compare|system|all|help]"
            echo ""
            echo "Commands:"
            echo "  basic       - Analyze basic profiling data"
            echo "  alternatives- Analyze with alternative methods (gprof, valgrind)"
            echo "  threading   - Analyze threading/process behavior"
            echo "  summary     - Generate performance summary"
            echo "  flamegraph  - Show flamegraph information"
            echo "  interactive - Show interactive analysis commands"
            echo "  compare     - Compare different profiling runs"
            echo "  system      - Show system and build information"
            echo "  all         - Run comprehensive analysis (default)"
            echo "  help        - Show this help"
            echo ""
            echo "Note: This script works without root privileges and adapts"
            echo "      to available permissions and data files."
            exit 0
            ;;
        *)
            print_error "Unknown command: $1"
            print_info "Run '$0 help' for usage information"
            exit 1
            ;;
    esac
    
    # Cleanup
    rm -f temp_*.txt
    
    print_success "\nAnalysis completed!"
    print_info "For interactive exploration, try the suggested commands above."
}

# Run main function
main "$@"
