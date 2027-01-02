# Find all subdirectories containing a Makefile
TEST_DIRS := $(patsubst %/Makefile,%,$(wildcard */Makefile))

.PHONY: all clean $(TEST_DIRS)

# Default: run all test suites
all: $(TEST_DIRS)

# Run an individual test directory (e.g., make memory)
$(TEST_DIRS):
	@echo "=== Running tests in $@ ==="
	$(MAKE) -C $@

# Clean all test directories
clean:
	@for dir in $(TEST_DIRS); do \
		echo "=== Cleaning $$dir ==="; \
		$(MAKE) -C $$dir clean; \
	done