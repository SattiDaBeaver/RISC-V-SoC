SIM ?= verilator
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += ../../src/memory/bus_decoder.sv
TOPLEVEL = bus_decoder
MODULE = test_bus_decoder

WAVES = 1
EXTRA_ARGS += --trace --trace-fst --trace-structs -Wall

include $(shell cocotb-config --makefiles)/Makefile.sim

clean::
	rm -rf dump.fst dump.vcd