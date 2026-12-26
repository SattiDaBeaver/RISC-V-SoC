import cocotb
from cocotb.clock import Clock
from tb.mem_model import MemModel
from tb.core_driver import CoreDriver

async def run_asm_test(dut, bin_path, cycles=600, stall_prob=0.0):
    mem = MemModel(dut, stall_prob=stall_prob)
    mem.load_bin(bin_path)
    drv = CoreDriver(dut)

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    cocotb.start_soon(mem.run())

    await drv.reset()
    await drv.run_cycles(cycles)
    await drv.halt()

    x0 = await drv.read_reg(0)
    assert x0 == 0, f"x0 must remain 0, got {x0:#x}"
    return drv, mem