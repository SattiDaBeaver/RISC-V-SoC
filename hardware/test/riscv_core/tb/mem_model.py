import random
import struct
from cocotb.triggers import RisingEdge


class MemModel:
    def __init__(self, dut, stall_prob=0.0):
        self.dut = dut
        self.stall_prob = stall_prob
        self.imem = []
        self.dmem = {}

    def load_bin(self, path):
        with open(path, "rb") as f:
            raw = f.read()
        # Pad to a 4-byte multiple if needed
        if len(raw) % 4:
            raw += b"\x00" * (4 - (len(raw) % 4))
        self.imem = list(struct.unpack(f"<{len(raw) // 4}I", raw))

    async def run(self):
        dut = self.dut
        dut.imem_ready.value = 0
        dut.dmem_ready.value = 0
        dut.imem_rdata.value = 0
        dut.dmem_rdata.value = 0

        while True:
            await RisingEdge(dut.clk)

            # IMEM: 1-cycle registered ready + optional random stall
            if dut.imem_valid.value and not dut.imem_ready.value:
                if random.random() >= self.stall_prob:
                    idx = int(dut.imem_addr.value) >> 2
                    dut.imem_rdata.value = self.imem[idx] if idx < len(self.imem) else 0x00000013
                    dut.imem_ready.value = 1
            else:
                dut.imem_ready.value = 0

            # DMEM: 1-cycle registered ready + optional random stall
            if dut.dmem_valid.value and not dut.dmem_ready.value:
                if random.random() >= self.stall_prob:
                    addr = int(dut.dmem_addr.value)
                    wstrb = int(dut.dmem_wstrobe.value)
                    if wstrb != 0:
                        word = self.dmem.get(addr, 0)
                        wdata = int(dut.dmem_wdata.value)
                        for b in range(4):
                            if (wstrb >> b) & 1:
                                mask = 0xFF << (8 * b)
                                word = (word & ~mask) | (wdata & mask)
                        self.dmem[addr] = word
                    else:
                        dut.dmem_rdata.value = self.dmem.get(addr, 0)
                    dut.dmem_ready.value = 1
            else:
                dut.dmem_ready.value = 0