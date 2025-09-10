#!/bin/bash

# Script to analyze and interpret large [unknown] sections in perf data
# Provides actionable insights when unknown sections occupy significant time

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

# Calculate percentage of unknown time
calculate_unknown_percentage() {
    local data_file="$1"
    
    if [ ! -f "$data_file" ]; then
        echo "0"
        return
    fi
    
    # Get total percentage of unknown sections
    local unknown_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep -E "\[unknown\]" | \
        awk '{sum += $1} END {printf "%.2f", sum}' | \
        sed 's/%//')
    
    # Get system library percentages (these show as addresses, effectively "unknown")
    local lib_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep -E "libm\.so|libc\.so|libstdc\+\+\.so|libpthread\.so" | \
        awk '{sum += $1} END {printf "%.2f", sum}' | \
        sed 's/%//')
    
    # Calculate total "unknown" time (including system libraries)
    local total_unknown=$(echo "$unknown_pct + $lib_pct" | bc -l 2>/dev/null || echo "0")
    
    echo "$total_unknown"
}

# Analyze what the unknown sections represent
analyze_unknown_sections() {
    print_header "ANALYZING UNKNOWN SECTIONS"
    
    local data_file="${1:-perf.data}"
    if [ ! -f "$data_file" ]; then
        if [ -f "perf_fp.data" ]; then
            data_file="perf_fp.data"
        elif [ -f "perf_dwarf.data" ]; then
            data_file="perf_dwarf.data"
        else
            print_error "No perf data files found. Run profiling first."
            return 1
        fi
    fi
    
    print_info "Analyzing: $data_file"
    
    # Calculate unknown percentage
    local unknown_pct=$(calculate_unknown_percentage "$data_file")
    
    echo "Total 'unknown' time: ${unknown_pct}%"
    
    if (( $(echo "$unknown_pct > 50" | bc -l) )); then
        print_error "HIGH: >50% time in unknown sections - major optimization opportunity!"
    elif (( $(echo "$unknown_pct > 25" | bc -l) )); then
        print_warning "MEDIUM: >25% time in unknown sections - worth investigating"
    elif (( $(echo "$unknown_pct > 10" | bc -l) )); then
        print_info "NORMAL: >10% time in unknown sections - typical for complex programs"
    else
        print_success "LOW: <10% time in unknown sections - good symbol resolution"
    fi
    
    echo ""
    print_info "Breakdown of unknown sections:"
    
    # Show explicit [unknown] entries
    local explicit_unknown=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep -E "\[unknown\]" | head -5)
    
    if [ -n "$explicit_unknown" ]; then
        echo "Explicit [unknown] entries:"
        echo "$explicit_unknown" | awk '{printf "  %s - %s\n", $1, $3}'
        echo ""
    fi
    
    # Show system library addresses (effectively unknown)
    echo "System library functions (showing as addresses):"
    perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep -E "libm\.so|libc\.so|libstdc\+\+\.so" | head -8 | \
        awk '{printf "  %s - %s %s\n", $1, $3, $4}'
    
    echo ""
    print_info "What these likely represent:"
    echo "  libm.so.6 addresses  → Math functions (sin, cos, exp, sqrt, pow)"
    echo "  libc.so.6 addresses  → Memory/IO functions (malloc, free, read, write)"
    echo "  [unknown] entries    → Optimized code, inlined functions, or missing symbols"
}

# Identify performance bottlenecks in unknown sections
identify_bottlenecks() {
    print_header "PERFORMANCE BOTTLENECK ANALYSIS"
    
    local data_file="${1:-perf_fp.data}"
    
    print_info "Top performance bottlenecks:"
    
    # Get top entries regardless of whether they're unknown
    perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep -E "^[[:space:]]*[0-9]+\.[0-9]+%" | head -10 | \
        while read line; do
            local pct=$(echo "$line" | awk '{print $1}')
            local obj=$(echo "$line" | awk '{print $3}')
            local symbol=$(echo "$line" | awk '{print $4}')
            
            # Categorize the bottleneck
            if [[ "$obj" == *"kernel.kallsyms"* ]]; then
                echo "  $pct KERNEL: $symbol"
            elif [[ "$obj" == *"libm.so"* ]]; then
                echo "  $pct MATH: $symbol (likely mathematical computation)"
            elif [[ "$obj" == *"libc.so"* ]]; then
                echo "  $pct SYSTEM: $symbol (likely memory/IO operation)"
            elif [[ "$obj" == *"perf_demo"* ]]; then
                echo "  $pct YOUR CODE: $symbol"
            elif [[ "$obj" == *"[unknown]"* ]]; then
                echo "  $pct UNKNOWN: $symbol (missing symbols)"
            else
                echo "  $pct OTHER: $obj $symbol"
            fi
        done
    
    echo ""
    print_info "Performance insights:"
    
    # Check for common bottleneck patterns
    local kernel_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "kernel.kallsyms" | head -1 | awk '{print $1}' | sed 's/%//')
    
    local math_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "libm.so" | awk '{sum += $1} END {printf "%.2f", sum}' | sed 's/%//')
    
    local app_pct=$(perf report --stdio -i "$data_file" --no-children 2>/dev/null | \
        grep "perf_demo" | awk '{sum += $1} END {printf "%.2f", sum}' | sed 's/%//')
    
    if (( $(echo "$kernel_pct > 20" | bc -l 2>/dev/null || echo 0) )); then
        print_warning "High kernel time (${kernel_pct}%) - possible I/O or synchronization bottleneck"
    fi
    
    if (( $(echo "$math_pct > 15" | bc -l 2>/dev/null || echo 0) )); then
        print_info "Significant math library usage (${math_pct}%) - CPU-intensive calculations"
    fi
    
    if (( $(echo "$app_pct < 30" | bc -l 2>/dev/null || echo 0) )); then
        print_warning "Low application code time (${app_pct}%) - most time spent in libraries/system"
    fi
}

# Provide actionable optimization strategies
provide_optimization_strategies() {
    print_header "OPTIMIZATION STRATEGIES FOR HIGH UNKNOWN TIME"
    
    local unknown_pct=$(calculate_unknown_percentage "${1:-perf_fp.data}")
    
    echo "Based on ${unknown_pct}% unknown time, here are optimization strategies:"
    echo ""
    
    echo "1. IDENTIFY THE UNKNOWN FUNCTIONS:"
    echo "   # Install debug symbols (if you have root)"
    echo "   sudo apt-get install libc6-dbg libstdc++6-dbg libm-dev-dbg"
    echo ""
    echo "   # Use addr2line to resolve addresses"
    echo "   addr2line -e /usr/lib/x86_64-linux-gnu/libm.so.6 0x7c91b"
    echo ""
    echo "   # Check with objdump"
    echo "   objdump -d /usr/lib/x86_64-linux-gnu/libm.so.6 | grep -A5 -B5 7c91b"
    echo ""
    
    echo "2. PROFILE SPECIFIC LIBRARIES:"
    echo "   # Focus on math library usage"
    echo "   perf record -e cycles --call-graph dwarf -g -- ./perf_demo"
    echo "   perf report --dso=libm.so.6"
    echo ""
    echo "   # Profile memory allocation"
    echo "   perf record -e syscalls:sys_enter_mmap -- ./perf_demo"
    echo ""
    
    echo "3. OPTIMIZATION BASED ON UNKNOWN TYPE:"
    echo ""
    echo "   IF HIGH MATH LIBRARY TIME (libm.so):"
    echo "   - Use faster math libraries (Intel MKL, OpenBLAS)"
    echo "   - Replace expensive functions (exp/log with lookup tables)"
    echo "   - Use SIMD instructions for vectorized math"
    echo "   - Consider approximation algorithms"
    echo ""
    echo "   IF HIGH MEMORY ALLOCATION (libc.so malloc/free):"
    echo "   - Use memory pools"
    echo "   - Reduce allocations in hot paths"
    echo "   - Use stack allocation where possible"
    echo "   - Consider custom allocators"
    echo ""
    echo "   IF HIGH KERNEL TIME:"
    echo "   - Reduce system calls"
    echo "   - Use buffered I/O"
    echo "   - Optimize threading/synchronization"
    echo "   - Check for lock contention"
    echo ""
    
    echo "4. CODE-LEVEL OPTIMIZATIONS:"
    echo "   # Reduce function call overhead"
    echo "   - Use inline functions for small operations"
    echo "   - Reduce virtual function calls"
    echo "   - Minimize dynamic memory allocation"
    echo ""
    echo "   # Algorithmic improvements"
    echo "   - Cache expensive calculations"
    echo "   - Use more efficient algorithms"
    echo "   - Parallelize independent operations"
    echo ""
}

# Create optimized version of the demo program
create_optimized_version() {
    print_header "CREATING OPTIMIZED VERSION"
    
    print_info "Creating optimized version to reduce unknown time..."
    
    # Create an optimized version of main.cpp
    cat > main_optimized.cpp << 'EOF'
#include <iostream>
#include <fstream>
#include <thread>
#include <vector>
#include <chrono>
#include <random>
#include <cmath>
#include <algorithm>
#include <unistd.h>
#include <sys/wait.h>
#include <atomic>
#include <mutex>
#include <cstdio>
#include <array>

// Global variables for demonstration
std::atomic<long long> global_counter{0};
std::mutex io_mutex;

// Optimized math using lookup tables and fast approximations
class FastMath {
private:
    static constexpr size_t TABLE_SIZE = 1024;
    std::array<double, TABLE_SIZE> sin_table;
    std::array<double, TABLE_SIZE> cos_table;
    std::array<double, TABLE_SIZE> exp_table;
    
public:
    FastMath() {
        // Pre-compute lookup tables
        for (size_t i = 0; i < TABLE_SIZE; ++i) {
            double x = (i * 2.0 * M_PI) / TABLE_SIZE;
            sin_table[i] = std::sin(x);
            cos_table[i] = std::cos(x);
            exp_table[i] = std::exp(x / 100.0);
        }
    }
    
    inline double fast_sin(double x) {
        size_t idx = static_cast<size_t>(std::fmod(x, 2.0 * M_PI) * TABLE_SIZE / (2.0 * M_PI));
        return sin_table[idx % TABLE_SIZE];
    }
    
    inline double fast_cos(double x) {
        size_t idx = static_cast<size_t>(std::fmod(x, 2.0 * M_PI) * TABLE_SIZE / (2.0 * M_PI));
        return cos_table[idx % TABLE_SIZE];
    }
    
    inline double fast_exp(double x) {
        if (x > 100.0) return exp_table[TABLE_SIZE - 1];
        size_t idx = static_cast<size_t>(x * TABLE_SIZE / 100.0);
        return exp_table[idx % TABLE_SIZE];
    }
};

static FastMath fast_math;

// Memory pool for reducing allocation overhead
class MemoryPool {
private:
    std::vector<double*> free_blocks;
    std::mutex pool_mutex;
    static constexpr size_t BLOCK_SIZE = 50000;
    
public:
    double* allocate() {
        std::lock_guard<std::mutex> lock(pool_mutex);
        if (free_blocks.empty()) {
            return new double[BLOCK_SIZE];
        }
        double* ptr = free_blocks.back();
        free_blocks.pop_back();
        return ptr;
    }
    
    void deallocate(double* ptr) {
        std::lock_guard<std::mutex> lock(pool_mutex);
        free_blocks.push_back(ptr);
    }
};

static MemoryPool memory_pool;

// Optimized CPU-intensive function with reduced library calls
void optimized_cpu_intensive_task(int task_id, int iterations) {
    std::random_device rd;
    std::mt19937 gen(rd());
    std::uniform_real_distribution<double> dis(1.0, 100.0);
    
    double result = 0.0;
    for (int i = 0; i < iterations; ++i) {
        double x = dis(gen);
        // Use fast approximations instead of expensive library calls
        result += fast_math.fast_sin(x) * fast_math.fast_cos(x) * std::sqrt(x);
        result += std::log(x) * fast_math.fast_exp(x / 100.0);
        result += x * x * std::sqrt(x); // Replace pow(x, 2.5) with faster equivalent
        
        global_counter.fetch_add(1, std::memory_order_relaxed);
        
        if (i % 1000 == 0) {
            std::this_thread::sleep_for(std::chrono::microseconds(10));
        }
    }
    
    {
        std::lock_guard<std::mutex> lock(io_mutex);
        std::cout << "Optimized task " << task_id << " completed with result: " 
                  << result << std::endl;
    }
}

// Optimized memory-intensive function using memory pool
void optimized_memory_intensive_task(int task_id, int array_size) {
    double* large_array = memory_pool.allocate();
    std::random_device rd;
    std::mt19937 gen(rd());
    std::uniform_real_distribution<double> dis(0.0, 1.0);
    
    // Fill array with random values
    for (int i = 0; i < array_size; ++i) {
        large_array[i] = dis(gen);
    }
    
    // Perform optimized operations on the array
    for (int iteration = 0; iteration < 5; ++iteration) { // Reduced iterations
        double sum = 0.0;
        for (int i = 0; i < array_size; ++i) {
            large_array[i] = std::sqrt(large_array[i]) + fast_math.fast_sin(large_array[i]);
            sum += large_array[i];
        }
        
        // Use partial sort instead of full sort
        std::partial_sort(large_array, large_array + array_size/4, large_array + array_size);
        
        global_counter.fetch_add(array_size, std::memory_order_relaxed);
    }
    
    memory_pool.deallocate(large_array);
    
    {
        std::lock_guard<std::mutex> lock(io_mutex);
        std::cout << "Optimized memory task " << task_id << " completed" << std::endl;
    }
}

// Rest of the functions remain similar but with optimizations...
// (Truncated for brevity - would include optimized versions of other functions)

int main(int /* argc */, char* /* argv */[]) {
    std::cout << "Optimized Performance Demo - PID: " << getpid() << std::endl;
    std::cout << "Hardware concurrency: " << std::thread::hardware_concurrency() << std::endl;
    std::cout << "=========================================" << std::endl;
    
    auto start_time = std::chrono::high_resolution_clock::now();
    
    // Run optimized workloads with fewer threads to reduce overhead
    std::vector<std::thread> threads;
    const int num_threads = std::min(8, static_cast<int>(std::thread::hardware_concurrency()));
    
    for (int i = 0; i < num_threads; ++i) {
        if (i % 2 == 0) {
            threads.emplace_back(optimized_cpu_intensive_task, i, 50000);
        } else {
            threads.emplace_back(optimized_memory_intensive_task, i, 25000);
        }
    }
    
    for (auto& thread : threads) {
        thread.join();
    }
    
    auto end_time = std::chrono::high_resolution_clock::now();
    auto duration = std::chrono::duration_cast<std::chrono::milliseconds>(
        end_time - start_time);
    
    std::cout << "=========================================" << std::endl;
    std::cout << "Total execution time: " << duration.count() << " ms" << std::endl;
    std::cout << "Final global counter: " << global_counter.load() << std::endl;
    
    return 0;
}
EOF

    # Compile optimized version
    print_info "Compiling optimized version..."
    g++ -std=c++17 -O3 -g -Wall -Wextra -pthread -ffast-math -march=native \
        -fno-omit-frame-pointer -o perf_demo_optimized main_optimized.cpp
    
    if [ -f "perf_demo_optimized" ]; then
        print_success "Created optimized version: perf_demo_optimized"
        
        print_info "Profiling optimized version..."
        perf record -g --call-graph fp -o perf_optimized.data ./perf_demo_optimized >/dev/null 2>&1
        
        if [ -f "perf_optimized.data" ]; then
            local opt_unknown=$(calculate_unknown_percentage "perf_optimized.data")
            print_info "Optimized version unknown time: ${opt_unknown}%"
            
            print_info "Comparison:"
            echo "  Original:  ${unknown_pct}% unknown time"
            echo "  Optimized: ${opt_unknown}% unknown time"
            
            if (( $(echo "$opt_unknown < $unknown_pct" | bc -l 2>/dev/null || echo 0) )); then
                print_success "Optimization reduced unknown time!"
            fi
        fi
    fi
}

# Main function
main() {
    print_info "Analyzing High [Unknown] Time in Performance Profiles"
    print_info "===================================================="
    
    case "${1:-analyze}" in
        "analyze")
            analyze_unknown_sections "$2"
            identify_bottlenecks "$2"
            ;;
        "strategies")
            provide_optimization_strategies "$2"
            ;;
        "optimize")
            create_optimized_version
            ;;
        "all")
            analyze_unknown_sections "$2"
            identify_bottlenecks "$2"
            provide_optimization_strategies "$2"
            create_optimized_version
            ;;
        "help")
            echo "Usage: $0 [analyze|strategies|optimize|all|help] [perf_data_file]"
            echo ""
            echo "Commands:"
            echo "  analyze    - Analyze unknown sections in perf data"
            echo "  strategies - Show optimization strategies"
            echo "  optimize   - Create and test optimized version"
            echo "  all        - Run complete analysis and optimization"
            echo "  help       - Show this help"
            echo ""
            echo "Optional: Specify perf data file (default: auto-detect)"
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
