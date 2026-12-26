
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += ../../../hardware/src/riscv_core/riscv_core.sv
TOPLEVEL = riscv_core
MODULE = tb_riscv

WAVES = 1
EXTRA_ARGS += --trace --trace-fst --trace-structs -Wall

include $(shell cocotb-config --makefiles)/Makefile.sim