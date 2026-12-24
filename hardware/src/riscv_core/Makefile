TOP     ?= riscv_core
RTL_SRC ?= riscv_core.sv

all: lint

lint:
	verilator --lint-only -Wall --top-module $(TOP) $(RTL_SRC)

.PHONY: lint all	