import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, ReadOnly, NextTimeStep

# Tiny hardcoded RV32I program:
#   0x00: ADDI x1, x0, 5        -> x1 = 5
#   0x04: ADDI x2, x0, 7        -> x2 = 7
#   0x08: ADD  x3, x1, x2       -> x3 = 12
#   0x0C: SW   x3, 0(x0)        -> dmem[0] = 12
#   0x10: LW   x4, 0(x0)        -> x4 = dmem[0] (12)
#   0x14: ADDI x0, x0, 99       -> x0 must stay 0
#   0x18: JAL  x0, 0            -> infinite self-loop (safe park)
PROGRAM = [
    0x00500093,  # addi x1, x0, 5
    0x00700113,  # addi x2, x0, 7
    0x002081B3,  # add  x3, x1, x2
    0x00302023,  # sw   x3, 0(x0)
    0x00002203,  # lw   x4, 0(x0)
    0x06300013,  # addi x0, x0, 99
    0x0000006F,  # jal  x0, 0
]

async def mem_responder(dut, dmem):
    dut.imem_ready.value = 1
    dut.dmem_ready.value = 0   
    dut.imem_rdata.value = 0
    dut.dmem_rdata.value = 0

    while True:
        await RisingEdge(dut.clk)

        # Instruction fetch
        if dut.imem_valid.value:
            idx = int(dut.imem_addr.value) >> 2
            dut.imem_rdata.value = PROGRAM[idx] if idx < len(PROGRAM) else 0x00000013

        # Data memory: 1-cycle registered ready/rdata handshake
        if dut.dmem_valid.value and not dut.dmem_ready.value:
            addr = int(dut.dmem_addr.value)
            wstrb = int(dut.dmem_wstrobe.value)
            if wstrb != 0:
                word = dmem.get(addr, 0)
                wdata = int(dut.dmem_wdata.value)
                for byte in range(4):
                    if (wstrb >> byte) & 1:
                        mask = 0xFF << (8 * byte)
                        word = (word & ~mask) | (wdata & mask)
                dmem[addr] = word
            else:
                dut.dmem_rdata.value = dmem.get(addr, 0)
            dut.dmem_ready.value = 1
        else:
            dut.dmem_ready.value = 0

async def read_reg(dut, idx):
    dut.debug_reg_addr.value = idx
    await ReadOnly()
    val = int(dut.debug_reg_data.value)
    await NextTimeStep()
    return val

@cocotb.test()
async def test_smoke(dut):
    dmem = {}

    # 1. Start clock & background memory
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    cocotb.start_soon(mem_responder(dut, dmem))

    # 2. Reset
    dut.sres.value = 1
    dut.debug_halt.value = 0
    dut.irq_timer.value = 0
    dut.irq_ext.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.sres.value = 0

    # 3. Run long enough for all 7 instructions (~5-6 cycles each)
    for _ in range(50):
        await RisingEdge(dut.clk)

    # 4. Halt cleanly and wait for debug_halted
    dut.debug_halt.value = 1
    while not int(dut.debug_halted.value):
        await RisingEdge(dut.clk)

    # 5. Check results
    assert await read_reg(dut, 0) == 0,  "x0 must always be 0"
    assert await read_reg(dut, 1) == 5,  "x1 should be 5"
    assert await read_reg(dut, 2) == 7,  "x2 should be 7"
    assert await read_reg(dut, 3) == 12, "x3 should be 12"
    assert await read_reg(dut, 4) == 12, "x4 should be 12 (from LW)"
    assert dmem.get(0, 0) == 12,         "dmem[0] should be 12 (from SW)"