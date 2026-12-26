import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, ReadOnly, NextTimeStep

# Tiny RV32I encoders so we don't need gcc/as just to debug the core
def _u(val, bits):
    return val & ((1 << bits) - 1)

def R(funct7, rs2, rs1, funct3, rd, opcode=0x33):
    return (_u(funct7, 7) << 25) | (_u(rs2, 5) << 20) | (_u(rs1, 5) << 15) | (_u(funct3, 3) << 12) | (_u(rd, 5) << 7) | opcode

def I(imm, rs1, funct3, rd, opcode=0x13):
    return (_u(imm, 12) << 20) | (_u(rs1, 5) << 15) | (_u(funct3, 3) << 12) | (_u(rd, 5) << 7) | opcode

def S(imm, rs2, rs1, funct3, opcode=0x23):
    imm = _u(imm, 12)
    return ((imm >> 5) << 25) | (_u(rs2, 5) << 20) | (_u(rs1, 5) << 15) | (_u(funct3, 3) << 12) | ((imm & 0x1F) << 7) | opcode

def U(imm20, rd, opcode):
    return (_u(imm20, 20) << 12) | (_u(rd, 5) << 7) | opcode

def J(imm, rd, opcode=0x6F):
    imm = _u(imm, 21)
    return (
        (((imm >> 20) & 0x1) << 31)
        | (((imm >> 1) & 0x3FF) << 21)
        | (((imm >> 11) & 0x1) << 20)
        | (((imm >> 12) & 0xFF) << 12)
        | (_u(rd, 5) << 7)
        | opcode
    )

# Shorthand instruction helpers
ADDI  = lambda rd, rs1, imm: I(imm, rs1, 0, rd, 0x13)
ANDI  = lambda rd, rs1, imm: I(imm, rs1, 7, rd, 0x13)
ORI   = lambda rd, rs1, imm: I(imm, rs1, 6, rd, 0x13)
XORI  = lambda rd, rs1, imm: I(imm, rs1, 4, rd, 0x13)
SLTI  = lambda rd, rs1, imm: I(imm, rs1, 2, rd, 0x13)
SLTIU = lambda rd, rs1, imm: I(imm, rs1, 3, rd, 0x13)
SLLI  = lambda rd, rs1, sh:  R(0x00, sh, rs1, 1, rd, 0x13)
SRLI  = lambda rd, rs1, sh:  R(0x00, sh, rs1, 5, rd, 0x13)
SRAI  = lambda rd, rs1, sh:  R(0x20, sh, rs1, 5, rd, 0x13)

ADD   = lambda rd, rs1, rs2: R(0x00, rs2, rs1, 0, rd)
SUB   = lambda rd, rs1, rs2: R(0x20, rs2, rs1, 0, rd)
SLL   = lambda rd, rs1, rs2: R(0x00, rs2, rs1, 1, rd)
SLT   = lambda rd, rs1, rs2: R(0x00, rs2, rs1, 2, rd)
SLTU  = lambda rd, rs1, rs2: R(0x00, rs2, rs1, 3, rd)
XOR   = lambda rd, rs1, rs2: R(0x00, rs2, rs1, 4, rd)
SRL   = lambda rd, rs1, rs2: R(0x00, rs2, rs1, 5, rd)
SRA   = lambda rd, rs1, rs2: R(0x20, rs2, rs1, 5, rd)
OR    = lambda rd, rs1, rs2: R(0x00, rs2, rs1, 6, rd)
AND   = lambda rd, rs1, rs2: R(0x00, rs2, rs1, 7, rd)

LW    = lambda rd, rs1, imm:  I(imm, rs1, 2, rd, 0x03)
SW    = lambda rs2, rs1, imm: S(imm, rs2, rs1, 2, 0x23)
LUI   = lambda rd, imm20:     U(imm20, rd, 0x37)
AUIPC = lambda rd, imm20:     U(imm20, rd, 0x17)
JAL   = lambda rd, imm:       J(imm, rd, 0x6F)
JALR  = lambda rd, rs1, imm:  I(imm, rs1, 0, rd, 0x67)

# Your full instruction test (every register x5..x30 should end up == 1)
PROGRAM = [
    # Operand setup
    ADDI(1, 0, 21),           # x1 = 21  (10101)
    ADDI(2, 0, 7),            # x2 = 7   (111)
    ADDI(3, 0, -4),           # x3 = -4

    # ANDI
    ANDI(5, 1, 0b1011100),
    XORI(5, 5, 0b10101),

    # ORI
    ORI(6, 1, 0b1011100),
    XORI(6, 6, 0b1011100),

    # ADDI
    ADDI(7, 1, 7),
    XORI(7, 7, 0b11101),

    # SLLI
    SLLI(8, 1, 6),
    XORI(8, 8, 0b10101000001),

    # SRLI
    SRLI(9, 1, 2),
    XORI(9, 9, 0b100),

    # AND
    AND(10, 1, 2),
    XORI(10, 10, 0b100),

    # OR
    OR(11, 1, 2),
    XORI(11, 11, 0b10110),

    # XOR
    XOR(12, 1, 2),
    XORI(12, 12, 0b10011),

    # ADD
    ADD(13, 1, 2),
    XORI(13, 13, 0b11101),

    # SUB
    SUB(14, 1, 2),
    XORI(14, 14, 0b1111),

    # SLL
    SLL(15, 2, 2),
    XORI(15, 15, 0b1110000001),

    # SRL
    SRL(16, 1, 2),
    XORI(16, 16, 1),

    # SLTU
    SLTU(17, 2, 1),
    XORI(17, 17, 0),

    # SLTIU
    SLTIU(18, 2, 21),
    XORI(18, 18, 0),

    # LUI
    LUI(19, 0),
    XORI(19, 19, 1),

    # SRAI
    SRAI(20, 3, 1),
    XORI(20, 20, -1),

    # SLT
    SLT(21, 3, 1),
    XORI(21, 21, 0),

    # SLTI
    SLTI(22, 3, 1),
    XORI(22, 22, 0),

    # SRA
    SRA(23, 1, 2),
    XORI(23, 23, 1),

    # AUIPC
    AUIPC(4, 4),
    SRLI(24, 4, 7),
    XORI(24, 24, 0b10000000),

    # JAL
    JAL(25, 4),               # x25 = PC+4, jump to next instruction (1f)
    # 1:
    AUIPC(4, 0),              # x4 = PC
    XOR(25, 25, 4),
    XORI(25, 25, 1),

    # JALR
    JALR(26, 4, 16),          # jump to PC(1:) + 16
    SUB(26, 26, 4),
    ADDI(26, 26, -15),

    # SW + LW (x2 + 1 = 8, word-aligned)
    SW(1, 2, 1),
    LW(27, 2, 1),
    XORI(27, 27, 0b10100),

    # Pad remaining
    ADDI(28, 0, 1),
    ADDI(29, 0, 1),

    # Success
    ADDI(30, 0, 1),

    # loop:
    JAL(0, 0),
]

async def mem_responder(dut, dmem):
    """1-cycle registered ready/rdata memory BFM."""
    dut.imem_ready.value = 1
    dut.dmem_ready.value = 0
    dut.imem_rdata.value = 0
    dut.dmem_rdata.value = 0

    while True:
        await RisingEdge(dut.clk)

        if dut.imem_valid.value:
            idx = int(dut.imem_addr.value) >> 2
            dut.imem_rdata.value = PROGRAM[idx] if idx < len(PROGRAM) else 0x00000013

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
async def test_all_rv32i_basic(dut):
    dmem = {}

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    cocotb.start_soon(mem_responder(dut, dmem))

    # Reset
    dut.sres.value = 1
    dut.debug_halt.value = 0
    dut.irq_timer.value = 0
    dut.irq_ext.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.sres.value = 0

    # Run long enough for all ~57 instructions (~5-6 cycles each) to park in `loop:`
    for _ in range(400):
        await RisingEdge(dut.clk)

    # Halt cleanly
    dut.debug_halt.value = 1
    while not int(dut.debug_halted.value):
        await RisingEdge(dut.clk)

    # Verify x0 stayed 0 and x5..x30 are all 1
    x0 = await read_reg(dut, 0)
    assert x0 == 0, f"x0 must be 0, got {x0:#x}"

    failures = []
    for r in range(5, 31):
        val = await read_reg(dut, r)
        if val != 1:
            failures.append(f"x{r} = {val:#010x} (expected 0x1)")

    assert not failures, "Failed registers:\n  " + "\n  ".join(failures)