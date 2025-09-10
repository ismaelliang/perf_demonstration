#!/bin/bash

# Script to compare different call graph methods and their ability to show system libraries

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

# Analyze frame pointer call graphs
analyze_fp() {
    print_header "FRAME POINTER CALL GRAPH ANALYSIS"
    
    if [ ! -f "perf_fp.data" ]; then
        print_warning "No frame pointer data found. Recording..."
        perf record -g --call-graph fp -o perf_fp.data ./perf_demo >/dev/null 2>&1 || return 1
    fi
    
    print_info "Frame Pointer Method Characteristics:"
    echo "- Relies on frame pointers (-fno-omit-frame-pointer)"
    echo "- Faster recording, smaller files"
    echo "- May miss inlined functions"
    echo "- Limited by compiler optimizations"
    echo ""
    
    print_info "System Library Visibility:"
    local lib_count=$(perf report --stdio -i perf_fp.data --no-children 2>/dev/null | grep -E "libc|libm|libstdc|libpthread" | wc -l)
    echo "System library entries found: $lib_count"
    
    print_info "Top system library functions (Frame Pointer):"
    perf report --stdio -i perf_fp.data --no-children 2>/dev/null | grep -E "libc|libm|libstdc" | head -5 | \
        awk '{printf "  %s %s %s\n", $1, $3, $4}' || echo "  None found with symbols"
    
    echo ""
    print_info "Your application functions (Frame Pointer):"
    perf report --stdio -i perf_fp.data --no-children 2>/dev/null | \
        grep -E "cpu_intensive_task|memory_intensive_task|io_intensive_task" | \
        awk '{printf "  %s %s\n", $1, $4}' | head -3 || echo "  Limited visibility"
}

# Analyze DWARF call graphs
analyze_dwarf() {
    print_header "DWARF CALL GRAPH ANALYSIS"
    
    if [ ! -f "perf_dwarf.data" ]; then
        print_warning "No DWARF data found. Recording..."
        perf record -g --call-graph dwarf -o perf_dwarf.data ./perf_demo >/dev/null 2>&1 || return 1
    fi
    
    print_info "DWARF Method Characteristics:"
    echo "- Uses DWARF debug information"
    echo "- More accurate call stacks"
    echo "- Larger files, more overhead"
    echo "- Better for optimized code"
    echo ""
    
    print_info "System Library Visibility:"
    local lib_count=$(perf report --stdio -i perf_dwarf.data --no-children 2>/dev/null | grep -E "libc|libm|libstdc|libpthread" | wc -l)
    echo "System library entries found: $lib_count"
    
    print_info "Top system library functions (DWARF):"
    perf report --stdio -i perf_dwarf.data --no-children 2>/dev/null | grep -E "libc|libm|libstdc" | head -5 | \
        awk '{printf "  %s %s %s\n", $1, $3, $4}' || echo "  None found with symbols"
    
    echo ""
    print_info "Your application functions (DWARF):"
    perf report --stdio -i perf_dwarf.data --no-children 2>/dev/null | \
        grep -E "cpu_intensive_task|memory_intensive_task|io_intensive_task" | \
        awk '{printf "  %s %s\n", $1, $4}' | head -3 || echo "  Limited visibility"
}

# Compare the methods
compare_methods() {
    print_header "COMPARISON: FRAME POINTER vs DWARF"
    
    echo "| Aspect                    | Frame Pointer (fp) | DWARF              |"
    echo "|---------------------------|--------------------|--------------------|"
    echo "| Recording Speed           | Fast               | Slower             |"
    echo "| File Size                 | Smaller            | Much Larger        |"
    echo "| Accuracy                  | Good               | Better             |"
    echo "| Inlined Functions         | May miss           | Shows              |"
    echo "| Optimized Code            | Limited            | Better             |"
    echo "| System Library Names      | Addresses only     | Addresses only     |"
    echo "| Your App Functions        | Good               | Better             |"
    echo ""
    
    if [ -f "perf_fp.data" ] && [ -f "perf_dwarf.data" ]; then
        print_info "File Size Comparison:"
        echo "Frame Pointer: $(ls -lh perf_fp.data | awk '{print $5}')"
        echo "DWARF:         $(ls -lh perf_dwarf.data | awk '{print $5}')"
        
        print_info "Sample Count Comparison:"
        local fp_samples=$(perf report --stdio -i perf_fp.data 2>/dev/null | grep "Samples:" | awk '{print $3}')
        local dwarf_samples=$(perf report --stdio -i perf_dwarf.data 2>/dev/null | grep "Samples:" | awk '{print $3}')
        echo "Frame Pointer: $fp_samples samples"
        echo "DWARF:         $dwarf_samples samples"
    fi
}

# Explain why system libraries show as addresses
explain_system_libraries() {
    print_header "WHY SYSTEM LIBRARIES SHOW AS ADDRESSES"
    
    echo "Both Frame Pointer and DWARF methods show system libraries as addresses"
    echo "(e.g., 0x000000000007c91b) rather than function names because:"
    echo ""
    echo "1. STRIPPED LIBRARIES:"
    echo "   - System libraries are compiled without debug symbols"
    echo "   - Only addresses are available, not function names"
    echo "   - This is normal for production systems"
    echo ""
    echo "2. MISSING DEBUG PACKAGES:"
    echo "   - Debug symbols are in separate packages (libc6-dbg, etc.)"
    echo "   - These are not installed by default"
    echo "   - Would require root access to install"
    echo ""
    echo "3. WHAT THE ADDRESSES REPRESENT:"
    echo "   - These are likely math functions (sin, cos, exp, etc.)"
    echo "   - Memory allocation functions (malloc, free)"
    echo "   - Threading primitives (pthread functions)"
    echo "   - File I/O functions (read, write, etc.)"
    echo ""
    
    print_info "Checking what these addresses might be:"
    if [ -f "perf_fp.data" ]; then
        echo "Most common library addresses:"
        perf report --stdio -i perf_fp.data --no-children 2>/dev/null | \
            grep -E "libm\.so\.6.*0x" | head -3 | \
            awk '{printf "  %s in %s (likely math function)\n", $4, $3}'
        
        perf report --stdio -i perf_fp.data --no-children 2>/dev/null | \
            grep -E "libc\.so\.6.*0x" | head -2 | \
            awk '{printf "  %s in %s (likely C library function)\n", $4, $3}'
    fi
}

# Show solutions for better system library visibility
show_solutions() {
    print_header "SOLUTIONS FOR BETTER SYSTEM LIBRARY VISIBILITY"
    
    echo "To see actual function names instead of addresses:"
    echo ""
    echo "1. INSTALL DEBUG PACKAGES (requires root):"
    echo "   sudo apt-get install libc6-dbg libstdc++6-dbg"
    echo "   sudo apt-get install libm-dev-dbg"
    echo ""
    echo "2. USE SYMBOL RESOLUTION TOOLS:"
    echo "   addr2line -e /usr/lib/x86_64-linux-gnu/libm.so.6 0x7c91b"
    echo "   objdump -d /usr/lib/x86_64-linux-gnu/libm.so.6 | grep 7c91b"
    echo ""
    echo "3. FOCUS ON YOUR APPLICATION CODE:"
    echo "   perf report --symbol-filter=cpu_intensive_task"
    echo "   perf report --dso=perf_demo"
    echo ""
    echo "4. BUILD WITH STATIC LINKING (if possible):"
    echo "   g++ -static -g -o perf_demo main.cpp"
    echo "   (This includes library code in your executable)"
    echo ""
    
    print_info "Practical approach for analysis:"
    echo "- Accept that system libraries show as addresses"
    echo "- Focus on your application functions (which have symbols)"
    echo "- Use the percentage data to understand where time is spent"
    echo "- The addresses still provide valuable performance insights"
}

# Generate comparison flamegraphs
generate_comparison_flamegraphs() {
    print_header "GENERATING COMPARISON FLAMEGRAPHS"
    
    if [ ! -d "/home/lyc/FlameGraph" ]; then
        print_warning "FlameGraph tools not found. Skipping flamegraph generation."
        return
    fi
    
    if [ -f "perf_fp.data" ]; then
        print_info "Generating Frame Pointer flamegraph..."
        perf script -i perf_fp.data 2>/dev/null | \
            /home/lyc/FlameGraph/stackcollapse-perf.pl | \
            /home/lyc/FlameGraph/flamegraph.pl --title="Frame Pointer Call Graph" > flamegraph_fp.svg
        print_success "Generated: flamegraph_fp.svg"
    fi
    
    if [ -f "perf_dwarf.data" ]; then
        print_info "Generating DWARF flamegraph..."
        perf script -i perf_dwarf.data 2>/dev/null | \
            /home/lyc/FlameGraph/stackcollapse-perf.pl | \
            /home/lyc/FlameGraph/flamegraph.pl --title="DWARF Call Graph" > flamegraph_dwarf.svg
        print_success "Generated: flamegraph_dwarf.svg"
    fi
    
    print_info "Compare the flamegraphs:"
    echo "firefox flamegraph_fp.svg flamegraph_dwarf.svg"
}

# Main function
main() {
    print_info "Call Graph Method Comparison"
    print_info "============================"
    
    case "${1:-all}" in
        "fp")
            analyze_fp
            ;;
        "dwarf")
            analyze_dwarf
            ;;
        "compare")
            analyze_fp
            analyze_dwarf
            compare_methods
            ;;
        "explain")
            explain_system_libraries
            ;;
        "solutions")
            show_solutions
            ;;
        "flamegraph")
            generate_comparison_flamegraphs
            ;;
        "all")
            analyze_fp
            analyze_dwarf
            compare_methods
            explain_system_libraries
            show_solutions
            generate_comparison_flamegraphs
            ;;
        "help")
            echo "Usage: $0 [fp|dwarf|compare|explain|solutions|flamegraph|all|help]"
            echo ""
            echo "Commands:"
            echo "  fp         - Analyze frame pointer call graphs"
            echo "  dwarf      - Analyze DWARF call graphs"
            echo "  compare    - Compare both methods"
            echo "  explain    - Explain why system libraries show as addresses"
            echo "  solutions  - Show solutions for better visibility"
            echo "  flamegraph - Generate comparison flamegraphs"
            echo "  all        - Run complete analysis (default)"
            echo "  help       - Show this help"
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
