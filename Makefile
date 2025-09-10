CXX = g++
CXXFLAGS = -std=c++17 -O2 -g -Wall -Wextra -pthread
TARGET = perf_demo
SOURCES = main.cpp

# Default target
all: $(TARGET)

# Build the main executable
$(TARGET): $(SOURCES)
	$(CXX) $(CXXFLAGS) -o $(TARGET) $(SOURCES)

# Debug build with more debugging info and no optimization
debug: CXXFLAGS = -std=c++17 -O0 -g3 -Wall -Wextra -pthread -DDEBUG
debug: $(TARGET)

# Release build with maximum optimization
release: CXXFLAGS = -std=c++17 -O3 -g -Wall -Wextra -pthread -DNDEBUG
release: $(TARGET)

# Clean build artifacts
clean:
	rm -f $(TARGET) temp_file_*.txt perf.data* flamegraph.svg

# Run the program
run: $(TARGET)
	./$(TARGET)

# Profile with perf record
profile: $(TARGET)
	sudo perf record -g --call-graph dwarf -F 99 ./$(TARGET)

# Generate perf report
report:
	sudo perf report

# Generate flamegraph (requires flamegraph tools)
flamegraph: perf.data
	sudo perf script | /opt/FlameGraph/stackcollapse-perf.pl | /opt/FlameGraph/flamegraph.pl > flamegraph.svg

# Install flamegraph tools (run once)
install-flamegraph:
	@echo "Installing FlameGraph tools..."
	@if [ ! -d "/opt/FlameGraph" ]; then \
		sudo git clone https://github.com/brendangregg/FlameGraph.git /opt/FlameGraph; \
		sudo chmod +x /opt/FlameGraph/*.pl; \
		echo "FlameGraph tools installed to /opt/FlameGraph"; \
	else \
		echo "FlameGraph tools already installed"; \
	fi

# Check if perf is available
check-perf:
	@which perf > /dev/null || (echo "Error: perf not found. Install with: sudo apt-get install linux-tools-generic" && exit 1)
	@echo "perf is available"

# Full profiling workflow
full-profile: check-perf $(TARGET)
	@echo "Starting full profiling workflow..."
	@echo "1. Running perf record..."
	sudo perf record -g --call-graph dwarf -F 99 ./$(TARGET)
	@echo "2. Generating text report..."
	sudo perf report --stdio > perf_report.txt
	@echo "3. Generating flamegraph (if tools available)..."
	@if [ -d "/opt/FlameGraph" ]; then \
		sudo perf script | /opt/FlameGraph/stackcollapse-perf.pl | /opt/FlameGraph/flamegraph.pl > flamegraph.svg; \
		echo "Flamegraph generated: flamegraph.svg"; \
	else \
		echo "FlameGraph tools not found. Run 'make install-flamegraph' first"; \
	fi
	@echo "Profiling complete!"
	@echo "Files generated:"
	@echo "  - perf.data (raw perf data)"
	@echo "  - perf_report.txt (text report)"
	@echo "  - flamegraph.svg (if FlameGraph tools available)"

# Help target
help:
	@echo "Available targets:"
	@echo "  all              - Build the program (default)"
	@echo "  debug            - Build with debug flags"
	@echo "  release          - Build with optimization"
	@echo "  clean            - Remove build artifacts"
	@echo "  run              - Run the program"
	@echo "  profile          - Run perf record on the program"
	@echo "  report           - Show perf report interactively"
	@echo "  flamegraph       - Generate flamegraph.svg"
	@echo "  install-flamegraph - Install FlameGraph tools"
	@echo "  check-perf       - Check if perf is available"
	@echo "  full-profile     - Complete profiling workflow"
	@echo "  help             - Show this help"

.PHONY: all debug release clean run profile report flamegraph install-flamegraph check-perf full-profile help
