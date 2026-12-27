// Auto-generated from mmap.toml — do not edit by hand
module bus_decoder (
    // Instruction Memory Port
    output logic        imem_ready,
    input  logic        imem_valid,
    input  logic [31:0] imem_addr,
    output logic [31:0] imem_rdata,

    // Data Memory Port
    output logic        dmem_ready,
    input  logic        dmem_valid,
    input  logic [31:0] dmem_addr,
    output logic [31:0] dmem_rdata,
    input  logic [31:0] dmem_wdata,
    input  logic [3:0]  dmem_wstrobe,

    // ibram
    input  logic        ibram_ready,
    output logic        ibram_valid,
    output logic [11:0] ibram_addr,
    input  logic [31:0] ibram_rdata,

    // dbram
    input  logic        dbram_ready,
    output logic        dbram_valid,
    output logic [11:0] dbram_addr,
    input  logic [31:0] dbram_rdata,
    output logic [31:0] dbram_wdata,
    output logic [3:0] dbram_wstrobe,

    // ledr
    output logic        ledr_valid,
    input  logic [9:0] ledr_rdata,
    output logic [9:0] ledr_wdata,
    output logic        ledr_wren,

    // hex_seg
    output logic        hex_seg_valid,
    output logic [2:0] hex_seg_addr,
    input  logic [6:0] hex_seg_rdata,
    output logic [6:0] hex_seg_wdata,
    output logic        hex_seg_wren
);

    logic _unused;
    assign _unused = &{1'b0, imem_addr[1:0], dmem_addr[1:0], 1'b0};

    always_comb begin : imem_memory_map
        imem_ready = imem_valid;
        imem_rdata = 32'h0000_0013; // NOP
        ibram_valid = 1'b0;
        ibram_addr  = '0;
        if (imem_addr <= 32'h00003FFF) begin
            imem_ready = ibram_ready;
            imem_rdata = ibram_rdata;
            ibram_valid  = imem_valid;
            ibram_addr   = imem_addr[13:2];
        end
    end

    always_comb begin : dmem_memory_map
        // Defaults
        dmem_ready   = dmem_valid;
        dmem_rdata   = '0;
        dbram_valid   = 1'b0;
        dbram_addr    = '0;
        dbram_wdata   = '0;
        dbram_wstrobe = '0;
        ledr_valid   = 1'b0;
        ledr_wdata   = '0;
        ledr_wren    = 1'b0;
        hex_seg_valid   = 1'b0;
        hex_seg_addr    = '0;
        hex_seg_wdata   = '0;
        hex_seg_wren    = 1'b0;
        if (dmem_addr <= 32'h00003FFF) begin
            dmem_ready    = dbram_ready;
            dmem_rdata    = dbram_rdata;
            dbram_valid    = dmem_valid;
            dbram_addr     = dmem_addr[13:2];
            dbram_wdata    = dmem_wdata;
            dbram_wstrobe  = dmem_wstrobe;
        end
        else if (dmem_addr == 32'h10000000) begin
            dmem_ready    = dmem_valid;
            dmem_rdata    = {22'b0, ledr_rdata};
            ledr_valid    = dmem_valid;
            ledr_wdata    = dmem_wdata[9:0];
            ledr_wren     = dmem_valid && (|dmem_wstrobe);
        end
        else if ((dmem_addr >= 32'h10010000) && (dmem_addr <= 32'h10010017)) begin
            dmem_ready    = dmem_valid;
            dmem_rdata    = {25'b0, hex_seg_rdata};
            hex_seg_valid    = dmem_valid;
            hex_seg_addr     = dmem_addr[4:2];
            hex_seg_wdata    = dmem_wdata[6:0];
            hex_seg_wren     = dmem_valid && (|dmem_wstrobe);
        end
    end

endmodule
