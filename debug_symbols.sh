#!/bin/bash

# Script to help debug and improve symbol resolution in perf/flamegraphs
# Addresses the [unknown] sections in flamegraphs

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

# Check what's causing [unknown] symbols
analyze_unknown_symbols() {
    print_header "ANALYZING [UNKNOWN] SYMBOLS"
    
    if [ ! -f "perf.data" ]; then
        print_error "No perf.data file found. Run profiling first."
        return 1
    fi
    
    print_info "Checking for unknown symbols in perf data..."
    
    # Extract unknown symbols from perf script
    perf script -i perf.data 2>/dev/null | grep -i "unknown\|\[unknown\]" | head -10 > unknown_samples.txt || true
    
    if [ -s unknown_samples.txt ]; then
        print_warning "Found unknown symbols:"
        cat unknown_samples.txt
        echo ""
    else
        print_success "No obvious [unknown] symbols found in perf script output"
    fi
    
    # Check for missing symbols in libraries
    print_info "Checking library symbol resolution..."
    perf report --stdio -i perf.data 2>/dev/null | grep -E "^\s*[0-9]+\.[0-9]+%.*\[unknown\]" | head -5 > unknown_report.txt || true
    
    if [ -s unknown_report.txt ]; then
        print_warning "Unknown symbols in perf report:"
        cat unknown_report.txt
    else
        print_info "No [unknown] symbols found in main perf report"
    fi
    
    rm -f unknown_samples.txt unknown_report.txt
}

# Check executable debug information
check_debug_info() {
    print_header "DEBUG INFORMATION ANALYSIS"
    
    if [ ! -f "perf_demo" ]; then
        print_error "perf_demo executable not found"
        return 1
    fi
    
    print_info "Checking executable debug information..."
    
    # Check if binary is stripped
    if file perf_demo | grep -q "not stripped"; then
        print_success "Executable is not stripped (has symbols)"
    else
        print_warning "Executable is stripped (no symbols)"
        print_info "Rebuild with: make debug"
    fi
    
    # Check for debug sections
    echo "Debug sections in executable:"
    objdump -h perf_demo | grep debug || echo "No debug sections found"
    
    echo ""
    print_info "Symbol table size:"
    objdump -t perf_demo | wc -l | awk '{print $1 " symbols"}'
    
    # Check DWARF debug info
    echo ""
    print_info "DWARF debug information:"
    if command -v readelf >/dev/null 2>&1; then
        readelf --debug-dump=info perf_demo 2>/dev/null | head -5 || echo "No DWARF debug info found"
    else
        print_info "readelf not available to check DWARF info"
    fi
}

# Check system library debug packages
check_system_debug_packages() {
    print_header "SYSTEM DEBUG PACKAGES"
    
    print_info "Checking for system library debug packages..."
    
    # Check common debug packages
    local packages_to_check=(
        "libc6-dbg"
        "libstdc++6-dbg" 
        "libgcc-s1-dbg"
        "linux-image-$(uname -r)-dbg"
    )
    
    for pkg in "${packages_to_check[@]}"; do
        if dpkg -l "$pkg" 2>/dev/null | grep -q "^ii"; then
            print_success "$pkg is installed"
        else
            print_warning "$pkg is not installed"
        fi
    done
    
    echo ""
    print_info "To install debug packages:"
    echo "  sudo apt-get install libc6-dbg libstdc++6-dbg"
    echo "  sudo apt-get install linux-image-\$(uname -r)-dbg"
    
    echo ""
    print_info "Checking debuginfo directories:"
    for dir in /usr/lib/debug /usr/share/gdb/auto-load; do
        if [ -d "$dir" ]; then
            print_success "$dir exists"
            echo "  Contents: $(ls "$dir" | wc -l) items"
        else
            print_warning "$dir does not exist"
        fi
    done
}

# Show what libraries are being used
analyze_libraries() {
    print_header "LIBRARY ANALYSIS"
    
    if [ ! -f "perf_demo" ]; then
        print_error "perf_demo executable not found"
        return 1
    fi
    
    print_info "Libraries used by perf_demo:"
    ldd perf_demo
    
    echo ""
    print_info "Checking if libraries have debug symbols..."
    
    # Get list of libraries
    local libs=($(ldd perf_demo | grep -o '/[^ ]*' | head -5))
    
    for lib in "${libs[@]}"; do
        if [ -f "$lib" ]; then
            local symbols=$(objdump -t "$lib" 2>/dev/null | wc -l)
            if [ "$symbols" -gt 10 ]; then
                echo "  $lib: $symbols symbols ✓"
            else
                echo "  $lib: $symbols symbols (likely stripped)"
            fi
        fi
    done
}

# Provide solutions for common [unknown] causes
provide_solutions() {
    print_header "SOLUTIONS FOR [UNKNOWN] SYMBOLS"
    
    echo "Common causes and solutions for [unknown] symbols in flamegraphs:"
    echo ""
    
    echo "1. STRIPPED BINARIES"
    echo "   Problem: Executable compiled without debug symbols"
    echo "   Solution: Rebuild with debug flags"
    echo "   Command: make clean && make debug"
    echo ""
    
    echo "2. MISSING SYSTEM DEBUG PACKAGES"
    echo "   Problem: System libraries don't have debug symbols"
    echo "   Solution: Install debug packages"
    echo "   Commands:"
    echo "     sudo apt-get update"
    echo "     sudo apt-get install libc6-dbg libstdc++6-dbg"
    echo "     sudo apt-get install linux-image-\$(uname -r)-dbg"
    echo ""
    
    echo "3. KERNEL SYMBOLS"
    echo "   Problem: Kernel addresses showing as [unknown]"
    echo "   Solution: Install kernel debug symbols or use --no-children"
    echo "   Commands:"
    echo "     sudo apt-get install linux-image-\$(uname -r)-dbg"
    echo "     Or: perf record --no-children"
    echo ""
    
    echo "4. PERMISSION ISSUES"
    echo "   Problem: Can't read symbol files due to permissions"
    echo "   Solution: Check /proc/sys/kernel/kptr_restrict"
    echo "   Command: cat /proc/sys/kernel/kptr_restrict"
    echo "   (0 = unrestricted, 1 = restricted, 2 = denied)"
    echo ""
    
    echo "5. OPTIMIZED CODE"
    echo "   Problem: Compiler optimizations remove symbols"
    echo "   Solution: Compile with -O1 instead of -O2/-O3"
    echo "   Command: make CXXFLAGS='-std=c++17 -O1 -g -Wall -Wextra -pthread'"
    echo ""
    
    echo "6. DYNAMIC LOADING"
    echo "   Problem: Dynamically loaded libraries not tracked"
    echo "   Solution: Use perf record with --call-graph dwarf"
    echo "   Command: perf record -g --call-graph dwarf ./perf_demo"
    echo ""
}

# Create improved builds with better symbol resolution
create_improved_builds() {
    print_header "CREATING IMPROVED BUILDS"
    
    print_info "Creating builds optimized for profiling..."
    
    # Build with maximum debug info
    print_info "1. Building with maximum debug information..."
    make clean
    make CXXFLAGS='-std=c++17 -O1 -g3 -ggdb3 -Wall -Wextra -pthread -fno-omit-frame-pointer' TARGET=perf_demo_debug
    
    if [ -f "perf_demo_debug" ]; then
        print_success "Created perf_demo_debug with enhanced symbols"
        echo "  Size: $(ls -lh perf_demo_debug | awk '{print $5}')"
        echo "  Symbols: $(objdump -t perf_demo_debug | wc -l)"
    fi
    
    # Build with frame pointers (better for call graphs)
    print_info "2. Building with frame pointers..."
    make CXXFLAGS='-std=c++17 -O2 -g -Wall -Wextra -pthread -fno-omit-frame-pointer' TARGET=perf_demo_fp
    
    if [ -f "perf_demo_fp" ]; then
        print_success "Created perf_demo_fp with frame pointers"
        echo "  Size: $(ls -lh perf_demo_fp | awk '{print $5}')"
    fi
    
    print_info "3. Test these builds with:"
    echo "  perf record -g --call-graph dwarf ./perf_demo_debug"
    echo "  perf record -g --call-graph fp ./perf_demo_fp"
}

# Generate improved flamegraph
generate_improved_flamegraph() {
    print_header "GENERATING IMPROVED FLAMEGRAPH"
    
    if [ ! -f "perf_demo_debug" ]; then
        print_warning "No debug build found. Creating one..."
        create_improved_builds
    fi
    
    if [ -f "perf_demo_debug" ]; then
        print_info "Recording with debug build..."
        perf record -g --call-graph dwarf -F 999 -o perf_debug.data ./perf_demo_debug 2>/dev/null || \
        perf record -g --call-graph fp -F 99 -o perf_debug.data ./perf_demo_debug 2>/dev/null || \
        print_error "Could not record with debug build"
        
        if [ -f "perf_debug.data" ] && [ -d "/home/lyc/FlameGraph" ]; then
            print_info "Generating improved flamegraph..."
            perf script -i perf_debug.data | \
                /home/lyc/FlameGraph/stackcollapse-perf.pl | \
                /home/lyc/FlameGraph/flamegraph.pl --title="Improved Flamegraph (Debug Build)" > flamegraph_improved.svg
            
            if [ -f "flamegraph_improved.svg" ]; then
                print_success "Generated improved flamegraph: flamegraph_improved.svg"
                local size=$(ls -lh flamegraph_improved.svg | awk '{print $5}')
                echo "  Size: $size"
            fi
        fi
    fi
}

# Main function
main() {
    print_info "Debug Symbols Analysis for Flamegraphs"
    print_info "======================================"
    
    case "${1:-analyze}" in
        "analyze")
            analyze_unknown_symbols
            check_debug_info
            ;;
        "libraries")
            analyze_libraries
            check_system_debug_packages
            ;;
        "solutions")
            provide_solutions
            ;;
        "improve")
            create_improved_builds
            ;;
        "flamegraph")
            generate_improved_flamegraph
            ;;
        "all")
            analyze_unknown_symbols
            check_debug_info
            analyze_libraries
            check_system_debug_packages
            provide_solutions
            create_improved_builds
            generate_improved_flamegraph
            ;;
        "help")
            echo "Usage: $0 [analyze|libraries|solutions|improve|flamegraph|all|help]"
            echo ""
            echo "Commands:"
            echo "  analyze    - Analyze unknown symbols in current profiling data"
            echo "  libraries  - Check library symbol availability"
            echo "  solutions  - Show solutions for [unknown] symbols"
            echo "  improve    - Create improved builds with better symbols"
            echo "  flamegraph - Generate improved flamegraph with debug build"
            echo "  all        - Run complete analysis and improvements"
            echo "  help       - Show this help"
            exit 0
            ;;
        *)
            print_error "Unknown command: $1"
            print_info "Run '$0 help' for usage information"
            exit 1
            ;;
    esac
    
    print_success "\nAnalysis completed!"
    print_info "For best results with flamegraphs:"
    echo "  1. Use debug builds (./debug_symbols.sh improve)"
    echo "  2. Install system debug packages"
    echo "  3. Use DWARF call graphs (--call-graph dwarf)"
    echo "  4. Consider lower optimization levels (-O1 instead of -O2)"
}

# Run main function
main "$@"
