SIM ?= verilator
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += ../../../hardware/src/riscv_core/riscv_core.sv
TOPLEVEL = riscv_core
MODULE = tb.test_suite

WAVES = 1
EXTRA_ARGS += --trace --trace-fst --trace-structs -Wall

# Assembly build rules

RISCV_PREFIX ?= riscv64-unknown-elf-
AS           := $(RISCV_PREFIX)as
OBJCOPY      := $(RISCV_PREFIX)objcopy
ASFLAGS      := -march=rv32i -mabi=ilp32

ASM_SRCS := $(wildcard assembly/*.s)
ASM_BINS := $(patsubst assembly/%.s,build/%.bin,$(ASM_SRCS))

# Targets
# Assemble .s files first, then run cocotb's default sim target
all: $(ASM_BINS) sim

build:
	mkdir -p build

build/%.bin: assembly/%.s | build
	$(AS) $(ASFLAGS) $< -o build/$*.o
	$(OBJCOPY) -O binary build/$*.o $@
	python3 bin2mif.py $@ build/$*.mif 4096
# Compile all assembly tests only (no simulation)
asm: $(ASM_BINS)

# Extend cocotb's built-in clean target
clean::
	rm -rf build dump.fst dump.vcd

.PHONY: asm

include $(shell cocotb-config --makefiles)/Makefile.sim