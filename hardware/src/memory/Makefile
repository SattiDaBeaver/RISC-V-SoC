TOP     ?= bus_decoder
RTL_SRC ?= bus_decoder.sv

all: lint

lint:
	verilator --lint-only -Wall --top-module $(TOP) $(RTL_SRC)

.PHONY: lint all	