import cocotb
from tb.harness import run_asm_test

@cocotb.test()
async def test_01_smoke(dut):
    drv, _ = await run_asm_test(dut, "build/01_smoke.bin", cycles=500, stall_prob=0.0)
    failures = []
    for r in range(5, 31):
        val = await drv.read_reg(r)
        if val != 1:
            failures.append(f"x{r} = {val:#010x} (expected 0x1)")
    assert not failures, "Failed registers:\n  " + "\n  ".join(failures)

@cocotb.test()
async def test_01_smoke_backpressure(dut):
    # Same test, but with 30% random bus stall probability
    drv, _ = await run_asm_test(dut, "build/01_smoke.bin", cycles=1200, stall_prob=0.3)
    failures = []
    for r in range(5, 31):
        val = await drv.read_reg(r)
        if val != 1:
            failures.append(f"x{r} = {val:#010x} (expected 0x1)")
    assert not failures, "Failed under backpressure:\n  " + "\n  ".join(failures)