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

// Global variables for demonstration
std::atomic<long long> global_counter{0};
std::mutex io_mutex;

// CPU-intensive function that performs mathematical calculations
void cpu_intensive_task(int task_id, int iterations) {
    std::random_device rd;
    std::mt19937 gen(rd());
    std::uniform_real_distribution<double> dis(1.0, 100.0);
    
    double result = 0.0;
    for (int i = 0; i < iterations; ++i) {
        double x = dis(gen);
        // Perform various mathematical operations
        result += std::sin(x) * std::cos(x) * std::sqrt(x);
        result += std::log(x) * std::exp(x / 100.0);
        result += std::pow(x, 2.5);
        
        // Simulate some atomic operations
        global_counter.fetch_add(1);
        
        // Add some variability in execution time
        if (i % 1000 == 0) {
            std::this_thread::sleep_for(std::chrono::microseconds(10));
        }
    }
    
    {
        std::lock_guard<std::mutex> lock(io_mutex);
        std::cout << "Task " << task_id << " completed with result: " 
                  << result << std::endl;
    }
}

// Memory-intensive function that allocates and manipulates large arrays
void memory_intensive_task(int task_id, int array_size) {
    std::vector<double> large_array(array_size);
    std::random_device rd;
    std::mt19937 gen(rd());
    std::uniform_real_distribution<double> dis(0.0, 1.0);
    
    // Fill array with random values
    for (int i = 0; i < array_size; ++i) {
        large_array[i] = dis(gen);
    }
    
    // Perform operations on the array
    for (int iteration = 0; iteration < 10; ++iteration) {
        double sum = 0.0;
        for (int i = 0; i < array_size; ++i) {
            large_array[i] = std::sqrt(large_array[i]) + std::sin(large_array[i]);
            sum += large_array[i];
        }
        
        // Sort the array (memory access intensive)
        std::sort(large_array.begin(), large_array.end());
        
        global_counter.fetch_add(array_size);
    }
    
    {
        std::lock_guard<std::mutex> lock(io_mutex);
        std::cout << "Memory task " << task_id << " completed" << std::endl;
    }
}

// I/O intensive function that performs file operations
void io_intensive_task(int task_id) {
    std::string filename = "temp_file_" + std::to_string(task_id) + ".txt";
    
    // Write data to file
    std::ofstream outfile(filename);
    for (int i = 0; i < 10000; ++i) {
        outfile << "Line " << i << " from task " << task_id << std::endl;
    }
    outfile.close();
    
    // Read data back
    std::ifstream infile(filename);
    std::string line;
    int line_count = 0;
    while (std::getline(infile, line)) {
        line_count++;
        // Simulate some processing
        if (line_count % 100 == 0) {
            std::this_thread::sleep_for(std::chrono::microseconds(50));
        }
    }
    infile.close();
    
    // Clean up
    std::remove(filename.c_str());
    
    {
        std::lock_guard<std::mutex> lock(io_mutex);
        std::cout << "I/O task " << task_id << " processed " << line_count 
                  << " lines" << std::endl;
    }
}

// Function to run multi-threaded workload
void run_multithreaded_workload() {
    std::cout << "Starting multi-threaded workload..." << std::endl;
    
    std::vector<std::thread> threads;
    const int num_threads = std::thread::hardware_concurrency();
    
    // Create different types of threads
    for (int i = 0; i < num_threads / 3; ++i) {
        threads.emplace_back(cpu_intensive_task, i, 100000);
    }
    
    for (int i = num_threads / 3; i < 2 * num_threads / 3; ++i) {
        threads.emplace_back(memory_intensive_task, i, 50000);
    }
    
    for (int i = 2 * num_threads / 3; i < num_threads; ++i) {
        threads.emplace_back(io_intensive_task, i);
    }
    
    // Wait for all threads to complete
    for (auto& thread : threads) {
        thread.join();
    }
    
    std::cout << "Multi-threaded workload completed. Global counter: " 
              << global_counter.load() << std::endl;
}

// Function to run multi-process workload
void run_multiprocess_workload() {
    std::cout << "Starting multi-process workload..." << std::endl;
    
    const int num_processes = 4;
    std::vector<pid_t> child_pids;
    
    for (int i = 0; i < num_processes; ++i) {
        pid_t pid = fork();
        
        if (pid == 0) {
            // Child process
            std::cout << "Child process " << i << " (PID: " << getpid() 
                      << ") starting..." << std::endl;
            
            // Each child does different work
            switch (i % 3) {
                case 0:
                    cpu_intensive_task(i + 100, 150000);
                    break;
                case 1:
                    memory_intensive_task(i + 100, 75000);
                    break;
                case 2:
                    io_intensive_task(i + 100);
                    break;
            }
            
            std::cout << "Child process " << i << " completed" << std::endl;
            exit(0);
        } else if (pid > 0) {
            // Parent process
            child_pids.push_back(pid);
        } else {
            perror("fork failed");
            exit(1);
        }
    }
    
    // Parent waits for all children
    for (pid_t pid : child_pids) {
        int status;
        waitpid(pid, &status, 0);
    }
    
    std::cout << "Multi-process workload completed" << std::endl;
}

// Recursive function to create call stack depth (for flamegraph demonstration)
double recursive_fibonacci(int n) {
    if (n <= 1) {
        // Add some computational work
        double result = 0.0;
        for (int i = 0; i < 1000; ++i) {
            result += std::sin(i) * std::cos(i);
        }
        return n + result * 0.00001;
    }
    return recursive_fibonacci(n - 1) + recursive_fibonacci(n - 2);
}

void recursive_workload() {
    std::cout << "Starting recursive workload (for call stack demonstration)..." << std::endl;
    
    std::vector<std::thread> threads;
    
    // Create threads that perform recursive operations
    for (int i = 0; i < 4; ++i) {
        threads.emplace_back([i]() {
            double result = recursive_fibonacci(25 + i);
            std::lock_guard<std::mutex> lock(io_mutex);
            std::cout << "Recursive thread " << i << " result: " << result << std::endl;
        });
    }
    
    for (auto& thread : threads) {
        thread.join();
    }
    
    std::cout << "Recursive workload completed" << std::endl;
}

int main(int /* argc */, char* /* argv */[]) {
    std::cout << "Performance Profiling Demo - PID: " << getpid() << std::endl;
    std::cout << "Hardware concurrency: " << std::thread::hardware_concurrency() << std::endl;
    std::cout << "=========================================" << std::endl;
    
    auto start_time = std::chrono::high_resolution_clock::now();
    
    // Run different workloads
    run_multithreaded_workload();
    std::cout << "\n";
    
    run_multiprocess_workload();
    std::cout << "\n";
    
    recursive_workload();
    std::cout << "\n";
    
    auto end_time = std::chrono::high_resolution_clock::now();
    auto duration = std::chrono::duration_cast<std::chrono::milliseconds>(
        end_time - start_time);
    
    std::cout << "=========================================" << std::endl;
    std::cout << "Total execution time: " << duration.count() << " ms" << std::endl;
    std::cout << "Final global counter: " << global_counter.load() << std::endl;
    
    return 0;
}
