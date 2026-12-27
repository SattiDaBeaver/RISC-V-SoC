RISCV_PREFIX ?= riscv64-unknown-elf-
AS           := $(RISCV_PREFIX)as
OBJCOPY      := $(RISCV_PREFIX)objcopy
ASFLAGS      := -march=rv32i -mabi=ilp32
BIN2MIF      := bin2mif.py
DEPTH        ?= 4096

# Usage: make ASM=path/to/file.s
ASM ?= ../../test/riscv_core/assembly/01_smoke.s
OBJ := $(ASM:.s=.o)
BIN := $(ASM:.s=.bin)
MIF := $(ASM:.s=.mif)

.PHONY: mif
mif: $(MIF)

$(MIF): $(ASM)
	$(AS) $(ASFLAGS) $< -o $(OBJ)
	$(OBJCOPY) -O binary $(OBJ) $(BIN)
	python3 $(BIN2MIF) $(BIN) $@ $(DEPTH)
	rm -f $(OBJ) $(BIN)