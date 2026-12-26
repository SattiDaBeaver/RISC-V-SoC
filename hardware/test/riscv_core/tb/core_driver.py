from cocotb.triggers import RisingEdge, ReadOnly, NextTimeStep


class CoreDriver:
    def __init__(self, dut):
        self.dut = dut

    async def reset(self, cycles=2):
        dut = self.dut
        dut.sres.value = 1
        dut.debug_halt.value = 0
        dut.irq_timer.value = 0
        dut.irq_ext.value = 0
        for _ in range(cycles):
            await RisingEdge(dut.clk)
        dut.sres.value = 0

    async def run_cycles(self, n):
        for _ in range(n):
            await RisingEdge(self.dut.clk)

    async def halt(self):
        self.dut.debug_halt.value = 1
        while not int(self.dut.debug_halted.value):
            await RisingEdge(self.dut.clk)

    async def read_reg(self, idx):
        self.dut.debug_reg_addr.value = idx
        await ReadOnly()
        val = int(self.dut.debug_reg_data.value)
        await NextTimeStep()
        return val