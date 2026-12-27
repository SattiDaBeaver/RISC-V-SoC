import cocotb
from cocotb.triggers import Timer


async def settle():
    await Timer(1, units="ns")


@cocotb.test()
async def test_imem_passthrough(dut):
    """Verify imem routes directly to ibram with word-aligned slicing."""
    dut.imem_valid.value = 1
    dut.imem_addr.value = 0x0000_0008  # word 2
    dut.ibram_ready.value = 1
    dut.ibram_rdata.value = 0x0010_0093
    await settle()

    assert dut.ibram_valid.value == 1
    assert dut.ibram_addr.value == 2
    assert dut.imem_ready.value == 1
    assert dut.imem_rdata.value == 0x0010_0093

    # Verify backpressure propagates
    dut.ibram_ready.value = 0
    await settle()
    assert dut.imem_ready.value == 0


@cocotb.test()
async def test_dmem_bram_range(dut):
    """Verify BRAM boundaries (0x0000 and 0x3FFF) and isolation from LEDR."""
    dut.dmem_valid.value = 1
    dut.dmem_wdata.value = 0xDEAD_BEEF
    dut.dmem_wstrobe.value = 0b1111
    dut.dbram_ready.value = 1
    dut.dbram_rdata.value = 0xCAFE_BABE
    dut.ledr_rdata.value = 0x3FF

    # Bottom of BRAM
    dut.dmem_addr.value = 0x0000_0000
    await settle()
    assert dut.dbram_valid.value == 1
    assert dut.dbram_addr.value == 0x000
    assert dut.dbram_wdata.value == 0xDEAD_BEEF
    assert dut.dbram_wstrobe.value == 0b1111
    assert dut.dmem_ready.value == 1
    assert dut.dmem_rdata.value == 0xCAFE_BABE
    assert dut.ledr_valid.value == 0

    # Top byte of BRAM (catches off-by-one < vs <= bugs)
    dut.dmem_addr.value = 0x0000_3FFF
    await settle()
    assert dut.dbram_valid.value == 1
    assert dut.dbram_addr.value == 0xFFF
    assert dut.ledr_valid.value == 0

    # Just outside BRAM (unmapped)
    dut.dmem_addr.value = 0x0000_4000
    await settle()
    assert dut.dbram_valid.value == 0
    assert dut.ledr_valid.value == 0
    assert dut.dmem_ready.value == 1  # must not hang
    assert dut.dmem_rdata.value == 0


@cocotb.test()
async def test_dmem_bram_backpressure(dut):
    """Verify dbram_ready=0 stalls dmem_ready."""
    dut.dmem_valid.value = 1
    dut.dmem_addr.value = 0x0000_0100
    dut.dbram_ready.value = 0
    await settle()

    assert dut.dbram_valid.value == 1
    assert dut.dmem_ready.value == 0


@cocotb.test()
async def test_dmem_ledr(dut):
    """Verify LEDR MMIO decode, zero-extension, slicing, and BRAM isolation."""
    dut.dmem_valid.value = 1
    dut.dmem_addr.value = 0x1000_0000
    dut.dmem_wdata.value = 0xFFFF_F2AA
    dut.dmem_wstrobe.value = 0b1111
    dut.ledr_rdata.value = 0x155
    dut.dbram_ready.value = 0
    await settle()

    assert dut.ledr_valid.value == 1
    assert dut.ledr_wdata.value == 0x2AA
    assert dut.ledr_wren.value == 0b1
    assert dut.dmem_ready.value == 1
    assert dut.dmem_rdata.value == 0x0000_0155
    assert dut.dbram_valid.value == 0