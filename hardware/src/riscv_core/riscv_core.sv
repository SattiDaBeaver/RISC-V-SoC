module riscv_core #(
    /* verilator lint_off UNUSEDPARAM */
    parameter ISA = "RV32I",
    /* verilator lint_on UNUSEDPARAM */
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
    /* verilator lint_off UNUSEDSIGNAL */
    input  logic        irq_timer,
    input  logic        irq_ext
    /* verilator lint_on UNUSEDSIGNAL */
);

    // Enums
    typedef enum logic [0:0] { 
        PC_BRANCH,
        PC_4
    } pc_sel_t;

    typedef enum logic[1:0] { 
        ALUA_RS1_DATA,
        ALUA_PC,
        ALUA_ZERO
    } alu_a_sel_t;

    typedef enum logic[1:0] { 
        ALUB_RS2_DATA,
        ALUB_IMM_EXT,
        ALUB_4
    } alu_b_sel_t;

    // Instruction Operation 
    typedef enum logic[7:0] {
        INSTR_NULL,
        // Arithmetic
        // Arithmetic R-Type
        INSTR_ADD,
        INSTR_SUB,
        INSTR_AND,
        INSTR_OR,
        INSTR_XOR,
        INSTR_SLL,
        INSTR_SRL,
        INSTR_SRA,
        INSTR_SLT,
        INSTR_SLTU,

        // Arithmetic I-Type
        INSTR_ADDI,
        INSTR_ANDI,
        INSTR_ORI,
        INSTR_XORI,
        INSTR_SLTI,
        INSTR_SLTIU,
        INSTR_SLLI,
        INSTR_SRLI,
        INSTR_SRAI,

        // Memory
        // Memory I-Type
        INSTR_LB,
        INSTR_LBU,
        INSTR_LH,
        INSTR_LHU,
        INSTR_LW,

        // Memory S-Type
        INSTR_SB,
        INSTR_SH,
        INSTR_SW,

        // Control
        // Control B-Type
        INSTR_BEQ,
        INSTR_BNE,
        INSTR_BLT,
        INSTR_BLTU,
        INSTR_BGE,
        INSTR_BGEU,

        // Control J-Type & I-Type
        INSTR_JAL,
        INSTR_JALR,

        // Other
        // Other U-Type
        INSTR_AUIPC,
        INSTR_LUI,

        // Other I-Type
        INSTR_EBREAK,
        INSTR_ECALL
    } instr_op_t;

    // Instruction Type
    typedef enum logic[2:0] { 
        TYPE_NULL,
        TYPE_I, 
        TYPE_S, 
        TYPE_B, 
        TYPE_U, 
        TYPE_J, 
        TYPE_R
    } instr_type_t;

    // ALU Operation
    typedef enum logic[4:0] { 
        ALU_NULL, // no operation
        
        // Arithmetic operations
        ALU_ADD, 
        ALU_SUB, 
        
        // Logical operations
        ALU_OR,
        ALU_XOR,
        ALU_AND,
        ALU_SLL,    // shift left logic
        ALU_SRL,    // shift right logic
        ALU_SRA,    // shift right arithmetic

        // Set operations
        ALU_SLT,    // set if less than
        ALU_SLTU    // set if less than unsigned
    } alu_op_t;

    // Branch Operation
    typedef enum logic[2:0] { 
        BRANCH_NULL,

        BRANCH_BEQ,    // branch if equal
        BRANCH_BNE,    // branch if NOT equal
        BRANCH_BLT,    // branch if less than
        BRANCH_BGE,    // branch if greater than or equal
        BRANCH_BLTU,   // branch if less than unsigned
        BRANCH_BGEU,   // branch if greater than or equal unsigned

        BRANCH_ALWAYS
    } branch_op_t;

    // Data Memory Operation
    typedef enum logic[3:0] { 
        MEM_NONE,

        MEM_LB,
        MEM_LBU,
        MEM_LH,
        MEM_LHU,
        MEM_LW,
        MEM_SB,
        MEM_SH,
        MEM_SW
    } mem_op_t;

    // Write Back Mux 
    typedef enum logic [1:0] { 
        WB_ALU,
        WB_MEM,
        WB_PC4
    } wb_sel_t;

    // State Transition Registers
    typedef struct packed {
        logic [31:0] pc;
        logic [31:0] instruction;
    } if_id_reg_t;

    typedef struct packed {
        logic [31:0] pc;
        logic [31:0] rs1_data;
        logic [31:0] rs2_data;
        alu_a_sel_t  alu_a_sel;
        alu_b_sel_t  alu_b_sel;
        alu_op_t     alu_op;
        branch_op_t  branch_op;
        logic [31:0] immediate_ext;
        logic [4:0]  rd_addr;
        mem_op_t     memory_op;
        logic        rf_wren;
        wb_sel_t     wb_sel;
    } id_ex_reg_t;

    typedef struct packed {
        logic [31:0] pc;
        logic [31:0] alu_result;
        logic [4:0]  rd_addr;
        logic        branch_taken;
        mem_op_t     memory_op;
        logic        rf_wren;
        wb_sel_t     wb_sel;
        logic [31:0] rs2_data;
    } ex_mem_reg_t;

    typedef struct packed {
        logic [31:0] pc;
        logic [31:0] alu_result;
        logic [4:0]  rd_addr;
        logic        rf_wren;
        wb_sel_t     wb_sel;
        logic [31:0] mem_rdata;
    } mem_wb_reg_t;

    // State Machine
    typedef enum logic [2:0] { 
        S_IDLE,
        S_FETCH,
        S_DECODE,
        S_EXECUTE,
        S_MEMORY,
        S_WRITEBACK
    } state_t;

    //=======================================
    //=======================================
    //=======================================
    
    //---------------------------------------
    // Wires
    //---------------------------------------
    // State Transition Registers
    if_id_reg_t  if_id;
    id_ex_reg_t  id_ex;
    ex_mem_reg_t ex_mem;
    mem_wb_reg_t mem_wb;

    // FSM Control Signals
    state_t state;
    state_t state_next;

    // Stages
    logic if_id_en;
    logic id_ex_en;
    logic ex_mem_en;
    logic mem_wb_en;
    logic wb_done;

    // IF Wires
    logic [31:0]    pc;
    logic [31:0]    pc_next;
    logic           pc_en;
    pc_sel_t        pc_sel;
    logic [31:0]    branch_result;

    // ID Wires
    logic [6:0]     opcode;
    logic [2:0]     funct3;
    logic [6:0]     funct7;
    instr_type_t    instruction_type;
    instr_op_t      instruction_op;
    logic [31:0]    immediate_ext;

    alu_op_t        alu_op;
    branch_op_t     branch_op;
    mem_op_t        memory_op;
    logic           rf_wren_decode;
    wb_sel_t        wb_sel;

    // RegFile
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
    logic [31:0]    alu_a_data;
    logic [31:0]    alu_b_data;

    alu_a_sel_t     alu_a_sel;
    alu_b_sel_t     alu_b_sel;

    logic           branch_taken;

    // MEM Wires
    logic           is_memory_op;

    //=======================================
    //=======================================
    //=======================================

    //---------------------------------------
    // State Machine Logic
    //---------------------------------------
    assign imem_valid = (state == S_FETCH);

    // State Transition Register Enables
    assign if_id_en = (state == S_FETCH) && imem_ready && imem_valid;
    assign id_ex_en   = (state == S_DECODE);
    assign ex_mem_en = (state == S_EXECUTE);
    assign mem_wb_en = (state == S_MEMORY)  && (!is_memory_op || (dmem_ready && dmem_valid));
    assign wb_done   = (state == S_WRITEBACK);
    
    always_comb begin : state_machine_comb
        case (state)
            S_IDLE: begin
                state_next = debug_halt ? S_IDLE : S_FETCH;
            end
            S_FETCH: begin
                state_next = if_id_en ? S_DECODE : S_FETCH;
            end
            S_DECODE: begin
                state_next = id_ex_en ? S_EXECUTE : S_DECODE;
            end
            S_EXECUTE: begin
                state_next = ex_mem_en ? S_MEMORY : S_EXECUTE;
            end
            S_MEMORY: begin
                state_next = mem_wb_en ? S_WRITEBACK : S_MEMORY;
            end
            S_WRITEBACK: begin
                if (debug_halt) begin
                    state_next = S_IDLE;
                end
                else if (wb_done) begin
                    state_next = S_FETCH;
                end
                else begin
                    state_next = S_WRITEBACK;
                end
            end
            default: begin
                state_next = S_IDLE;
            end
        endcase
    end

    always_ff @(posedge clk) begin : state_machine_ff
        if (sres) begin
            state <= S_IDLE;
        end
        else begin
            state <= state_next;
        end
    end

    // Debugger Ports
    assign debug_pc = pc;
    assign debug_halted = (state == S_IDLE);

    //---------------------------------------
    // Instruction Fetch Logic
    //---------------------------------------
    assign branch_result = {ex_mem.alu_result[31:1], 1'b0};
    assign pc_en         = (state == S_WRITEBACK);
    assign pc_sel        = ex_mem.branch_taken ? PC_BRANCH : PC_4;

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

    // IF-ID State Transition Register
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

    assign opcode  = if_id.instruction[6:0];
    assign funct3  = if_id.instruction[14:12];
    assign funct7  = if_id.instruction[31:25];

    assign rs1_addr = if_id.instruction[19:15];
    assign rs2_addr = if_id.instruction[24:20];
    assign rd_addr  = if_id.instruction[11:7];


    always_comb begin : instruction_type_decode
        casez(opcode) 
            7'b011_0011: begin
                instruction_type = TYPE_R;
            end
            7'b001_0011, 7'b000_0011, 7'b110_0111, 7'b111_0011: begin
                instruction_type = TYPE_I;
            end
            7'b010_0011: begin
                instruction_type = TYPE_S;
            end
            7'b110_0011: begin
                instruction_type = TYPE_B;
            end
            7'b110_1111: begin
                instruction_type = TYPE_J;
            end
            7'b011_0111, 7'b001_0111: begin
                instruction_type = TYPE_U;
            end
            default: begin
                instruction_type = TYPE_NULL;
            end
        endcase
    end

    always_comb begin : instruction_decode
        casez ({funct7, funct3, opcode})
            // Arithmetic R-Type
            17'b0000000_000_0110011: instruction_op = INSTR_ADD;
            17'b0100000_000_0110011: instruction_op = INSTR_SUB;
            17'b0000000_100_0110011: instruction_op = INSTR_XOR;
            17'b0000000_110_0110011: instruction_op = INSTR_OR;
            17'b0000000_111_0110011: instruction_op = INSTR_AND;
            17'b0000000_001_0110011: instruction_op = INSTR_SLL;
            17'b0000000_101_0110011: instruction_op = INSTR_SRL;
            17'b0100000_101_0110011: instruction_op = INSTR_SRA;
            17'b0000000_010_0110011: instruction_op = INSTR_SLT;
            17'b0000000_011_0110011: instruction_op = INSTR_SLTU;
            
            // Arithmetic I-Type
            17'b???????_000_0010011: instruction_op = INSTR_ADDI;
            17'b???????_111_0010011: instruction_op = INSTR_ANDI;
            17'b???????_110_0010011: instruction_op = INSTR_ORI;
            17'b???????_100_0010011: instruction_op = INSTR_XORI;
            17'b???????_010_0010011: instruction_op = INSTR_SLTI;
            17'b???????_011_0010011: instruction_op = INSTR_SLTIU;
            17'b0000000_001_0010011: instruction_op = INSTR_SLLI;
            17'b0000000_101_0010011: instruction_op = INSTR_SRLI;
            17'b0100000_101_0010011: instruction_op = INSTR_SRAI;

            // Memory I-Type
            17'b???????_000_0000011: instruction_op = INSTR_LB;
            17'b???????_100_0000011: instruction_op = INSTR_LBU;
            17'b???????_001_0000011: instruction_op = INSTR_LH;
            17'b???????_101_0000011: instruction_op = INSTR_LHU;
            17'b???????_010_0000011: instruction_op = INSTR_LW;

            // Memory S-Type 
            17'b???????_000_0100011: instruction_op = INSTR_SB;
            17'b???????_001_0100011: instruction_op = INSTR_SH;
            17'b???????_010_0100011: instruction_op = INSTR_SW;

            // Control B-Type
            17'b???????_000_1100011: instruction_op = INSTR_BEQ;
            17'b???????_001_1100011: instruction_op = INSTR_BNE;
            17'b???????_100_1100011: instruction_op = INSTR_BLT;
            17'b???????_110_1100011: instruction_op = INSTR_BLTU;
            17'b???????_101_1100011: instruction_op = INSTR_BGE;
            17'b???????_111_1100011: instruction_op = INSTR_BGEU;

            // Control J-Type & I-Type
            17'b???????_???_1101111: instruction_op = INSTR_JAL;
            17'b???????_000_1100111: instruction_op = INSTR_JALR;

            // Other U-Type
            17'b???????_???_0010111: instruction_op = INSTR_AUIPC;
            17'b???????_???_0110111: instruction_op = INSTR_LUI;

            // Environment and System Calls
            17'b0000000_000_1110011: begin
                case (if_id.instruction[31:20])
                    12'h000: instruction_op = INSTR_ECALL;
                    12'h001: instruction_op = INSTR_EBREAK;
                    default: instruction_op = INSTR_NULL;
                endcase
            end
            default: instruction_op = INSTR_NULL;
        endcase
    end

    always_comb begin : immediate_decode
        case (instruction_type)
            TYPE_I: begin
                immediate_ext = {{20{if_id.instruction[31]}}, if_id.instruction[31:20]};
            end

            TYPE_S: begin
                immediate_ext = {{20{if_id.instruction[31]}}, if_id.instruction[31:25], if_id.instruction[11:7]};
            end

            TYPE_B: begin
                immediate_ext = {{20{if_id.instruction[31]}}, if_id.instruction[7], if_id.instruction[30:25], if_id.instruction[11:8], 1'b0};
            end

            TYPE_U: begin
                immediate_ext = {if_id.instruction[31:12], 12'b0}; 
            end

            TYPE_J: begin
                immediate_ext = {{12{if_id.instruction[31]}}, if_id.instruction[19:12], if_id.instruction[20], if_id.instruction[30:21], 1'b0};
            end

            TYPE_R: begin
                immediate_ext = '0;
            end

            default: begin
                immediate_ext = '0;
            end
        endcase
    end

    // ALU Mux Control Signal
    always_comb begin : alu_src_sel_decode
        alu_a_sel = ALUA_RS1_DATA;
        alu_b_sel = ALUB_RS2_DATA;

        case (instruction_type)
            TYPE_R: begin
                alu_a_sel = ALUA_RS1_DATA;
                alu_b_sel = ALUB_RS2_DATA;
            end

            TYPE_I: begin
                // Covers ALU-I, Loads, and JALR (rs1 + imm)
                alu_a_sel = ALUA_RS1_DATA;
                alu_b_sel = ALUB_IMM_EXT;
            end

            TYPE_S: begin
                // Address = rs1 + imm
                alu_a_sel = ALUA_RS1_DATA;
                alu_b_sel = ALUB_IMM_EXT;
            end

            TYPE_B: begin
                // Branch target = pc + imm
                alu_a_sel = ALUA_PC;
                alu_b_sel = ALUB_IMM_EXT;
            end

            TYPE_J: begin
                // JAL target = pc + imm
                alu_a_sel = ALUA_PC;
                alu_b_sel = ALUB_IMM_EXT;
            end

            TYPE_U: begin
                // LUI = 0 + imm, AUIPC = pc + imm
                alu_a_sel = (instruction_op == INSTR_LUI) ? ALUA_ZERO : ALUA_PC;
                alu_b_sel = ALUB_IMM_EXT;
            end

            default: begin
                alu_a_sel = ALUA_ZERO;
                alu_b_sel = ALUB_IMM_EXT;
            end
        endcase
    end

    // ALU Operation Control Signal
    always_comb begin : alu_op_decode
        alu_op = ALU_ADD;

        case (instruction_op)
            INSTR_SUB:                  alu_op = ALU_SUB;
            INSTR_OR,   INSTR_ORI:      alu_op = ALU_OR;
            INSTR_XOR,  INSTR_XORI:     alu_op = ALU_XOR;
            INSTR_AND,  INSTR_ANDI:     alu_op = ALU_AND;
            INSTR_SLL,  INSTR_SLLI:     alu_op = ALU_SLL;
            INSTR_SRL,  INSTR_SRLI:     alu_op = ALU_SRL;
            INSTR_SRA,  INSTR_SRAI:     alu_op = ALU_SRA;
            INSTR_SLT,  INSTR_SLTI:     alu_op = ALU_SLT;
            INSTR_SLTU, INSTR_SLTIU:    alu_op = ALU_SLTU;
            INSTR_ADD,  INSTR_ADDI, INSTR_LB,   INSTR_LBU,  
            INSTR_LH, INSTR_LHU,  INSTR_LW, INSTR_SB,   
            INSTR_SH,   INSTR_SW, INSTR_BEQ,  INSTR_BNE,  
            INSTR_BLT, INSTR_BGE,  INSTR_BLTU, INSTR_BGEU, 
            INSTR_JAL,INSTR_JALR, INSTR_AUIPC, INSTR_LUI:
                        alu_op = ALU_ADD;
            default:    alu_op = ALU_NULL;
        endcase
    end

    // Branch Operation Control Signal
    always_comb begin : branch_op_decode
        case (instruction_op)
            INSTR_BEQ:              branch_op = BRANCH_BEQ;
            INSTR_BNE:              branch_op = BRANCH_BNE;
            INSTR_BLT:              branch_op = BRANCH_BLT;
            INSTR_BGE:              branch_op = BRANCH_BGE;
            INSTR_BLTU:             branch_op = BRANCH_BLTU;
            INSTR_BGEU:             branch_op = BRANCH_BGEU;
            INSTR_JAL, INSTR_JALR:  branch_op = BRANCH_ALWAYS;
            default:                branch_op = BRANCH_NULL;
        endcase
    end
    
    // Memory Operation Decode
    always_comb begin : memory_op_decode
        case (instruction_op)
            INSTR_LB:  memory_op = MEM_LB;
            INSTR_LBU: memory_op = MEM_LBU;
            INSTR_LH:  memory_op = MEM_LH;
            INSTR_LHU: memory_op = MEM_LHU;
            INSTR_LW:  memory_op = MEM_LW;
            INSTR_SB:  memory_op = MEM_SB;
            INSTR_SH:  memory_op = MEM_SH;
            INSTR_SW:  memory_op = MEM_SW;
            default:   memory_op = MEM_NONE;
        endcase
    end

    // Write Back Mux Decode
    always_comb begin : wb_control_decode
        rf_wren_decode  = 1'b0;
        wb_sel          = WB_ALU;

        case (instruction_type)
            TYPE_R, TYPE_U: begin
                rf_wren_decode  = 1'b1;
                wb_sel          = WB_ALU;
            end

            TYPE_I: begin
                if (instruction_op inside {INSTR_LB, INSTR_LBU, INSTR_LH, INSTR_LHU, INSTR_LW}) begin
                    rf_wren_decode = 1'b1;
                    wb_sel         = WB_MEM;
                end else if (instruction_op == INSTR_JALR) begin
                    rf_wren_decode = 1'b1;
                    wb_sel         = WB_PC4;
                end else if (instruction_op inside {INSTR_ECALL, INSTR_EBREAK, INSTR_NULL}) begin
                    rf_wren_decode = 1'b0;
                end else begin
                    rf_wren_decode = 1'b1;
                    wb_sel         = WB_ALU;
                end
            end

            TYPE_J: begin
                rf_wren_decode = 1'b1;
                wb_sel         = WB_PC4;
            end

            TYPE_S, TYPE_B: begin
                rf_wren_decode = 1'b0;
            end

            default: begin
                rf_wren_decode = 1'b0;
                wb_sel         = WB_ALU;
            end
        endcase
    end

    // Register File (TODO: maybe make this a separate module)
    always_ff @(posedge clk) begin : register_file_reg
        if (rf_wren && (mem_wb.rd_addr != 5'b0)) begin
            reg_file[mem_wb.rd_addr] <= rd_data;
        end
    end
    always_comb begin : register_file_comb
        rs1_data = (rs1_addr == 5'b0) ? 32'b0 : reg_file[rs1_addr];
        rs2_data = (rs2_addr == 5'b0) ? 32'b0 : reg_file[rs2_addr];
        debug_reg_data = (debug_reg_addr == 5'b0) ? 32'b0 : reg_file[debug_reg_addr];
    end

    // ID-EX State Transition Register
    always_ff @(posedge clk) begin
        if (sres) begin
            id_ex <= '0;
        end else if (id_ex_en) begin
            id_ex.pc                <= if_id.pc;
            id_ex.rs1_data          <= rs1_data;
            id_ex.rs2_data          <= rs2_data;
            id_ex.alu_a_sel         <= alu_a_sel;
            id_ex.alu_b_sel         <= alu_b_sel;
            id_ex.alu_op            <= alu_op;
            id_ex.branch_op         <= branch_op;
            id_ex.immediate_ext     <= immediate_ext;
            id_ex.rd_addr           <= rd_addr;
            id_ex.memory_op         <= memory_op;
            id_ex.rf_wren           <= rf_wren_decode;
            id_ex.wb_sel            <= wb_sel;
        end
    end

    //---------------------------------------
    // Execute Logic
    //---------------------------------------

    always_comb begin : src_a_mux
        case (id_ex.alu_a_sel)
            ALUA_RS1_DATA: begin
                alu_a_data = id_ex.rs1_data;
            end
            ALUA_PC: begin
                alu_a_data = id_ex.pc;
            end
            ALUA_ZERO: begin
                alu_a_data = 32'b0;
            end
            default: begin
                alu_a_data = 32'b0;
            end
        endcase
    end

    always_comb begin : src_b_mux
        case (id_ex.alu_b_sel)
            ALUB_RS2_DATA: begin
                alu_b_data = id_ex.rs2_data;
            end
            ALUB_IMM_EXT: begin
                alu_b_data = id_ex.immediate_ext;
            end
            ALUB_4: begin
                alu_b_data = 32'd4;
            end
            default: begin
                alu_b_data = 32'b0;
            end
        endcase
    end

    always_comb begin : arithmetic_logic_unit
        case (id_ex.alu_op)
            ALU_ADD:  alu_result = alu_a_data + alu_b_data;
            ALU_SUB:  alu_result = alu_a_data - alu_b_data;
            ALU_OR:   alu_result = alu_a_data | alu_b_data;
            ALU_XOR:  alu_result = alu_a_data ^ alu_b_data;
            ALU_AND:  alu_result = alu_a_data & alu_b_data;
            ALU_SLL:  alu_result = alu_a_data << alu_b_data[4:0];
            ALU_SRL:  alu_result = alu_a_data >> alu_b_data[4:0];
            ALU_SRA:  alu_result = $unsigned($signed(alu_a_data) >>> alu_b_data[4:0]);
            ALU_SLT:  alu_result = {31'b0, ($signed(alu_a_data) < $signed(alu_b_data))};
            ALU_SLTU: alu_result = {31'b0, (alu_a_data < alu_b_data)};
            default:  alu_result = 32'b0;
        endcase
    end

    always_comb begin : branch_compute
        case (id_ex.branch_op)
            BRANCH_BEQ:    branch_taken = (id_ex.rs1_data == id_ex.rs2_data);
            BRANCH_BNE:    branch_taken = (id_ex.rs1_data != id_ex.rs2_data);
            BRANCH_BLT:    branch_taken = ($signed(id_ex.rs1_data) <  $signed(id_ex.rs2_data));
            BRANCH_BGE:    branch_taken = ($signed(id_ex.rs1_data) >= $signed(id_ex.rs2_data));
            BRANCH_BLTU:   branch_taken = (id_ex.rs1_data <  id_ex.rs2_data);
            BRANCH_BGEU:   branch_taken = (id_ex.rs1_data >= id_ex.rs2_data);
            BRANCH_ALWAYS: branch_taken = 1'b1;
            default:       branch_taken = 1'b0;
        endcase
    end

    // EX-MEM State Transition Register
    always_ff @(posedge clk) begin
        if (sres) begin
            ex_mem <= '0;
        end else if (ex_mem_en) begin
            ex_mem.pc               <= id_ex.pc;
            ex_mem.alu_result       <= alu_result;
            ex_mem.rd_addr          <= id_ex.rd_addr;
            ex_mem.branch_taken     <= branch_taken;
            ex_mem.memory_op        <= id_ex.memory_op;
            ex_mem.rf_wren          <= id_ex.rf_wren;
            ex_mem.wb_sel           <= id_ex.wb_sel;
            ex_mem.rs2_data         <= id_ex.rs2_data;
        end
    end

    //---------------------------------------
    // Memory Stage Logic
    //---------------------------------------
    assign is_memory_op = (ex_mem.memory_op != MEM_NONE);

    // Transaction Signals
    assign dmem_valid = (state == S_MEMORY) && is_memory_op;
    assign dmem_addr  = {ex_mem.alu_result[31:2], 2'b00};

    logic [1:0]  byte_offset;
    logic [31:0] mem_rdata_ext;

    assign byte_offset = ex_mem.alu_result[1:0];

    // Store Logic
    always_comb begin : dmem_store_logic
        dmem_wdata   = 32'b0;
        dmem_wstrobe = 4'b0000; 

        case (ex_mem.memory_op)
            MEM_SB: begin
                dmem_wdata   = {4{ex_mem.rs2_data[7:0]}};
                dmem_wstrobe = 4'b0001 << byte_offset;
            end
            MEM_SH: begin
                dmem_wdata   = {2{ex_mem.rs2_data[15:0]}};
                dmem_wstrobe = byte_offset[1] ? 4'b1100 : 4'b0011;
            end
            MEM_SW: begin
                dmem_wdata   = ex_mem.rs2_data;
                dmem_wstrobe = 4'b1111;
            end
            default: begin
                dmem_wdata   = 32'b0;
                dmem_wstrobe = 4'b0000;
            end
        endcase
    end

    // Load Logic
    always_comb begin : dmem_load_logic
        mem_rdata_ext = dmem_rdata;

        case (ex_mem.memory_op)
            MEM_LB: begin
                case (byte_offset)
                    2'b00: mem_rdata_ext = {{24{dmem_rdata[7]}},  dmem_rdata[7:0]};
                    2'b01: mem_rdata_ext = {{24{dmem_rdata[15]}}, dmem_rdata[15:8]};
                    2'b10: mem_rdata_ext = {{24{dmem_rdata[23]}}, dmem_rdata[23:16]};
                    2'b11: mem_rdata_ext = {{24{dmem_rdata[31]}}, dmem_rdata[31:24]};
                endcase
            end
            MEM_LBU: begin
                case (byte_offset)
                    2'b00: mem_rdata_ext = {24'b0, dmem_rdata[7:0]};
                    2'b01: mem_rdata_ext = {24'b0, dmem_rdata[15:8]};
                    2'b10: mem_rdata_ext = {24'b0, dmem_rdata[23:16]};
                    2'b11: mem_rdata_ext = {24'b0, dmem_rdata[31:24]};
                endcase
            end
            MEM_LH: begin
                mem_rdata_ext = byte_offset[1]
                    ? {{16{dmem_rdata[31]}}, dmem_rdata[31:16]}
                    : {{16{dmem_rdata[15]}}, dmem_rdata[15:0]};
            end
            MEM_LHU: begin
                mem_rdata_ext = byte_offset[1]
                    ? {16'b0, dmem_rdata[31:16]}
                    : {16'b0, dmem_rdata[15:0]};
            end
            MEM_LW: begin
                mem_rdata_ext = dmem_rdata;
            end
            default: begin
                mem_rdata_ext = 32'b0;
            end
        endcase
    end

    // MEM-WB State Transition Register
    always_ff @(posedge clk) begin
        if (sres) begin
            mem_wb <= '0;
        end else if (mem_wb_en) begin
            mem_wb.pc               <= ex_mem.pc;
            mem_wb.alu_result       <= ex_mem.alu_result;
            mem_wb.rf_wren          <= ex_mem.rf_wren;
            mem_wb.wb_sel           <= ex_mem.wb_sel;
            mem_wb.mem_rdata        <= mem_rdata_ext;
            mem_wb.rd_addr          <= ex_mem.rd_addr;
        end
    end

    //---------------------------------------
    // Write-back Stage Logic
    //---------------------------------------
    assign rf_wren = (state == S_WRITEBACK) && mem_wb.rf_wren;

    always_comb begin : wb_mux
        case (mem_wb.wb_sel)
            WB_ALU:  rd_data = mem_wb.alu_result;
            WB_MEM:  rd_data = mem_wb.mem_rdata;
            WB_PC4:  rd_data = mem_wb.pc + 32'd4;
            default: rd_data = 32'b0;
        endcase
    end
endmodule
