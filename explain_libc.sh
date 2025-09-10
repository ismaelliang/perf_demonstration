#!/bin/bash

# Script to explain what libc.so.6 does and analyze its usage in perf profiles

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

# Explain what libc.so.6 is
explain_libc() {
    print_header "WHAT IS libc.so.6?"
    
    echo "libc.so.6 is the GNU C Library (glibc) - the core system library that provides:"
    echo ""
    echo "1. MEMORY MANAGEMENT:"
    echo "   - malloc(), calloc(), realloc(), free()"
    echo "   - Memory allocation and deallocation"
    echo "   - Heap management"
    echo ""
    echo "2. INPUT/OUTPUT OPERATIONS:"
    echo "   - printf(), scanf(), fopen(), fread(), fwrite()"
    echo "   - File operations: open(), read(), write(), close()"
    echo "   - Stream operations: stdin, stdout, stderr"
    echo ""
    echo "3. STRING OPERATIONS:"
    echo "   - strlen(), strcpy(), strcat(), strcmp()"
    echo "   - memcpy(), memset(), memmove()"
    echo "   - String manipulation functions"
    echo ""
    echo "4. SYSTEM CALLS INTERFACE:"
    echo "   - Wrapper functions for kernel system calls"
    echo "   - Process management: fork(), exec(), wait()"
    echo "   - Thread support: pthread functions (sometimes)"
    echo ""
    echo "5. TIME AND SLEEP FUNCTIONS:"
    echo "   - sleep(), nanosleep(), usleep()"
    echo "   - Time functions: time(), clock(), gettimeofday()"
    echo ""
    echo "6. STANDARD LIBRARY FUNCTIONS:"
    echo "   - exit(), abort(), atexit()"
    echo "   - Environment variables: getenv(), setenv()"
    echo "   - Random numbers: rand(), srand()"
}

# Analyze libc usage in perf data
analyze_libc_usage() {
    print_header "libc.so.6 USAGE IN YOUR PROFILE"
    
    local data_file="${1:-perf_fp.data}"
    if [ ! -f "$data_file" ]; then
        print_warning "No perf data file found: $data_file"
        return 1
    fi
    
    print_info "Analyzing libc.so.6 usage in: $data_file"
    
    # Get total libc usage
    local libc_total=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "libc.so.6" | awk '{sum += $1} END {printf "%.2f", sum}')
    
    echo "Total time in libc.so.6: ${libc_total}%"
    
    if (( $(echo "$libc_total < 1" | bc -l 2>/dev/null || echo 1) )); then
        print_success "Very low libc usage - not a performance bottleneck"
    elif (( $(echo "$libc_total < 5" | bc -l 2>/dev/null || echo 0) )); then
        print_info "Low libc usage - normal for most applications"
    elif (( $(echo "$libc_total < 15" | bc -l 2>/dev/null || echo 0) )); then
        print_warning "Moderate libc usage - may be worth investigating"
    else
        print_warning "High libc usage - significant performance impact"
    fi
    
    echo ""
    print_info "Specific libc.so.6 functions called:"
    
    # Show specific libc functions
    perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "libc.so.6" | head -15 | \
        while read line; do
            local pct=$(echo "$line" | awk '{print $1}')
            local symbol=$(echo "$line" | awk '{print $4}')
            
            # Explain what each function likely does
            case "$symbol" in
                *malloc*|*calloc*|*realloc*|*free*)
                    echo "  $pct $symbol - Memory allocation/deallocation"
                    ;;
                *write*|*read*|*printf*|*fprintf*)
                    echo "  $pct $symbol - I/O operations"
                    ;;
                *sleep*|*nanosleep*)
                    echo "  $pct $symbol - Sleep/timing functions"
                    ;;
                *pthread*|*mutex*|*lock*)
                    echo "  $pct $symbol - Threading/synchronization"
                    ;;
                *str*|*mem*)
                    echo "  $pct $symbol - String/memory operations"
                    ;;
                *0x*)
                    echo "  $pct $symbol - Unknown libc function (address)"
                    ;;
                *)
                    echo "  $pct $symbol - Other libc function"
                    ;;
            esac
        done
}

# Compare libc vs libm vs your code
compare_library_usage() {
    print_header "LIBRARY USAGE COMPARISON"
    
    local data_file="${1:-perf_fp.data}"
    if [ ! -f "$data_file" ]; then
        return 1
    fi
    
    # Calculate percentages for different components
    local libc_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "libc.so.6" | awk '{sum += $1} END {printf "%.2f", sum}')
    
    local libm_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "libm.so.6" | awk '{sum += $1} END {printf "%.2f", sum}')
    
    local libstdc_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "libstdc" | awk '{sum += $1} END {printf "%.2f", sum}')
    
    local app_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "perf_demo.*perf_demo" | awk '{sum += $1} END {printf "%.2f", sum}')
    
    local kernel_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "kernel.kallsyms" | head -1 | awk '{print $1}' | sed 's/%//')
    
    echo "Performance breakdown:"
    echo ""
    printf "%-20s %8s  %s\n" "Component" "Time" "What it does"
    echo "----------------------------------------------------"
    printf "%-20s %7s%%  %s\n" "Kernel" "${kernel_pct:-0}" "System calls, I/O, scheduling"
    printf "%-20s %7s%%  %s\n" "Math library (libm)" "${libm_pct:-0}" "sin, cos, exp, sqrt, pow, log"
    printf "%-20s %7s%%  %s\n" "C library (libc)" "${libc_pct:-0}" "malloc, printf, file I/O"
    printf "%-20s %7s%%  %s\n" "C++ library" "${libstdc_pct:-0}" "iostream, containers, strings"
    printf "%-20s %7s%%  %s\n" "Your application" "${app_pct:-0}" "Your C++ code"
    
    echo ""
    print_info "Analysis:"
    
    if (( $(echo "$libm_pct > $libc_pct" | bc -l 2>/dev/null || echo 0) )); then
        echo "• Math operations dominate over memory/I/O operations"
        echo "• Your program is CPU-bound (computational)"
    else
        echo "• Memory/I/O operations significant relative to math"
        echo "• Your program may be I/O or memory-bound"
    fi
    
    if (( $(echo "$libc_pct > 10" | bc -l 2>/dev/null || echo 0) )); then
        echo "• High libc usage suggests memory allocation or I/O bottlenecks"
        echo "• Consider optimizing malloc/free patterns or file operations"
    fi
}

# Show common libc bottlenecks and solutions
show_libc_optimizations() {
    print_header "OPTIMIZING libc.so.6 USAGE"
    
    echo "Common libc bottlenecks and solutions:"
    echo ""
    
    echo "1. MEMORY ALLOCATION BOTTLENECKS:"
    echo "   Problem: Frequent malloc()/free() calls"
    echo "   Symptoms: High time in malloc, calloc, free functions"
    echo "   Solutions:"
    echo "     - Use memory pools"
    echo "     - Reduce allocation frequency"
    echo "     - Use stack allocation where possible"
    echo "     - Consider custom allocators (tcmalloc, jemalloc)"
    echo ""
    
    echo "2. I/O BOTTLENECKS:"
    echo "   Problem: Frequent file operations or printf calls"
    echo "   Symptoms: High time in write, read, printf functions"
    echo "   Solutions:"
    echo "     - Use buffered I/O"
    echo "     - Batch write operations"
    echo "     - Avoid printf in hot paths"
    echo "     - Use faster I/O methods (mmap for large files)"
    echo ""
    
    echo "3. STRING OPERATIONS:"
    echo "   Problem: Expensive string manipulations"
    echo "   Symptoms: High time in strlen, strcpy, strcmp"
    echo "   Solutions:"
    echo "     - Cache string lengths"
    echo "     - Use string views instead of copies"
    echo "     - Optimize string concatenation"
    echo "     - Use C++ strings efficiently"
    echo ""
    
    echo "4. SLEEP/TIMING FUNCTIONS:"
    echo "   Problem: Excessive sleeping or timing calls"
    echo "   Symptoms: High time in nanosleep, usleep"
    echo "   Solutions:"
    echo "     - Reduce sleep frequency"
    echo "     - Use more efficient timing mechanisms"
    echo "     - Consider event-driven approaches"
    echo ""
    
    print_info "For your specific profile:"
    local data_file="${1:-perf_fp.data}"
    if [ -f "$data_file" ]; then
        local has_write=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | grep -c "write" || echo 0)
        local has_sleep=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | grep -c "sleep" || echo 0)
        local has_malloc=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | grep -c "malloc\|free" || echo 0)
        
        if [ "$has_write" -gt 0 ]; then
            echo "• I/O operations detected - consider buffering output"
        fi
        if [ "$has_sleep" -gt 0 ]; then
            echo "• Sleep operations detected - review timing logic"
        fi
        if [ "$has_malloc" -gt 0 ]; then
            echo "• Memory allocation detected - consider memory pools"
        fi
        
        if [ "$has_write" -eq 0 ] && [ "$has_sleep" -eq 0 ] && [ "$has_malloc" -eq 0 ]; then
            print_success "No obvious libc bottlenecks detected"
        fi
    fi
}

# Main function
main() {
    print_info "libc.so.6 Analysis and Optimization Guide"
    print_info "=========================================="
    
    case "${1:-all}" in
        "explain")
            explain_libc
            ;;
        "analyze")
            analyze_libc_usage "$2"
            ;;
        "compare")
            compare_library_usage "$2"
            ;;
        "optimize")
            show_libc_optimizations "$2"
            ;;
        "all")
            explain_libc
            analyze_libc_usage "$2"
            compare_library_usage "$2"
            show_libc_optimizations "$2"
            ;;
        "help")
            echo "Usage: $0 [explain|analyze|compare|optimize|all|help] [perf_data_file]"
            echo ""
            echo "Commands:"
            echo "  explain  - Explain what libc.so.6 is and what it does"
            echo "  analyze  - Analyze libc usage in perf data"
            echo "  compare  - Compare libc vs other library usage"
            echo "  optimize - Show optimization strategies for libc bottlenecks"
            echo "  all      - Run complete analysis (default)"
            echo "  help     - Show this help"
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
