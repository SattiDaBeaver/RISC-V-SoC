module riscv_core #(
    parameter ISA = "RV32I",
    parameter logic [31:0] RESET_PC = 32'h0000_0000
) (
    // Clock and Reset
    input  logic        clk,
    input  logic        sres,

    // Debugger Port
    input  logic        debug_halt,
    output logic        debug_halted,
    input  logic [4:0]  debug_reg_addr,
    output logic [31:0] debug_reg_data,
    output logic [31:0] debug_pc,

    // Instruction Memory Port (RO)
    input  logic        imem_ready,
    output logic        imem_valid,
    output logic [31:0] imem_addr, 
    input  logic [31:0] imem_rdata,

    // Data Memory Port (WR)
    input  logic        dmem_ready,
    output logic        dmem_valid,
    output logic [31:0] dmem_addr,
    input  logic [31:0] dmem_rdata,
    output logic [31:0] dmem_wdata,
    output logic [3:0]  dmem_wstrobe,

    // Interrupts
    input  logic        irq_timer,
    input  logic        irq_ext
);

    // Enums
    typedef enum logic [0:0] { 
        PC_BRANCH,
        PC_4
    } pc_sel_t;

    // State Transition Registers
    typedef struct packed {
        logic [31:0] pc;
        logic [31:0] instruction;
    } if_id_reg_t;

    // State Machine
    typedef enum logic [2:0] { 
        S_IDLE,
        S_FETCH,
        S_DECODE,
        S_EXECUTE,
        S_MEMORY,
        S_WRITEBACK
    } state_t;

    //---------------------------------------
    // Wires
    //---------------------------------------
    // State Transition Registers
    if_id_reg_t if_id;

    // FSM Control Signals
    state_t state;
    state_t state_next;

    // Stages
    logic if_id_en;
    logic id_ex_en;
    logic ex_mem_en;
    logic mem_wb_en;

    // IF Wires
    logic [31:0]    pc;
    logic [31:0]    pc_next;
    logic           pc_en;
    pc_sel_t        pc_sel;
    logic [31:0]    branch_result;

    // ID Wires
    logic [31:0]    reg_file [0:31];

    logic [4:0]     rs1_addr;
    logic [4:0]     rs2_addr;
    logic [4:0]     rd_addr;

    logic [31:0]    rs1_data;
    logic [31:0]    rs2_data;
    logic [31:0]    rd_data;

    logic           rf_wren;

    // EX Wires
    logic [31:0]    alu_result;

    //---------------------------------------
    // State Machine Logic
    //---------------------------------------
    assign imem_valid = (state == S_FETCH);


    //---------------------------------------
    // Instruction Fetch Logic
    //---------------------------------------
    assign if_id_en = (state == S_FETCH) && imem_ready && imem_valid;

    assign branch_result = alu_result;

    always_comb begin : pc_mux
        case (pc_sel) 
            PC_BRANCH: begin
                pc_next = branch_result;
            end
            PC_4: begin
                pc_next = pc + 32'd4;
            end
            default: begin
                pc_next = 32'b0;
            end
        endcase
    end

    always_ff @(posedge clk) begin : program_counter
        if (sres) begin
            pc <= RESET_PC;
        end
        else if (pc_en) begin
            pc <= pc_next;
        end
    end

    always_ff @(posedge clk) begin
        if (sres) begin
            if_id <= '0;
        end else if (if_id_en) begin
            if_id.pc            <= pc;
            if_id.instruction   <= imem_rdata;
        end
    end

    assign imem_addr = pc;

    //---------------------------------------
    // Instruction Decode Logic
    //---------------------------------------

    always_comb begin : instruction_decode
        
    end

    always_comb begin : immediate_decode
        
    end

    always_ff @(posedge clk) begin : register_file_reg
        if (rf_wren && (rd_addr != 5'b0)) begin
            reg_file[rd_addr] = rd_data;
        end
    end
    always_comb begin : register_file_comb
        rs1_data = (rs1_addr == 5'b0) ? 32'b0 : reg_file[rs1_addr];
        rs2_data = (rs2_addr == 5'b0) ? 32'b0 : reg_file[rs2_addr];
    end
endmodule