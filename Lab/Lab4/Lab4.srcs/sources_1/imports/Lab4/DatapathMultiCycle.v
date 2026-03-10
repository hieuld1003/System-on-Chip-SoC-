/* INSERT NAME AND PENNKEY HERE */

`timescale 1ns / 1ns

`include "cla.v"
`include "DividerUnsignedPipelined.v"

`define REG_SIZE 31
`define OPCODE_SIZE 6

module RegFile (
    input      [        4:0] rd,
    input      [`REG_SIZE:0] rd_data,
    input      [        4:0] rs1,
    output reg [`REG_SIZE:0] rs1_data,
    input      [        4:0] rs2,
    output reg [`REG_SIZE:0] rs2_data,
    input                    clk,
    input                    we,
    input                    rst
);
    localparam N = 32;
    // CRITICAL: Name 'regs' must be preserved for testbench
    reg [`REG_SIZE:0] regs[0:N-1];
    integer i;

    // --- Read Logic (Async) ---
    always @(*) begin
        // R0 is always 0
        rs1_data = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
        rs2_data = (rs2 == 5'd0) ? 32'd0 : regs[rs2];
    end

    // --- Write Logic (Sync) ---
    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < N; i = i + 1) regs[i] <= 32'd0;
        end else if (we && (rd != 5'd0)) begin
            regs[rd] <= rd_data;
        end
    end
endmodule

module DatapathMultiCycle (
    input                    clk,
    input                    rst,
    output reg               halt,
    output     [`REG_SIZE:0] pc_to_imem,
    input      [`REG_SIZE:0] inst_from_imem,
    output reg [`REG_SIZE:0] addr_to_dmem,
    input      [`REG_SIZE:0] load_data_from_dmem,
    output reg [`REG_SIZE:0] store_data_to_dmem,
    output reg [        3:0] store_we_to_dmem
);

    // --- Instruction Decoding ---
    wire [6:0] op_code;
    wire [4:0] rd, rs1, rs2;
    wire [2:0] funct3;
    wire [6:0] funct7;
    assign {funct7, rs2, rs1, funct3, rd, op_code} = inst_from_imem;

    // --- Immediate Extraction ---
    wire [11:0] imm_i_raw = inst_from_imem[31:20];
    wire [11:0] imm_s_raw = {funct7, rd};
    wire [12:0] imm_b_raw = {funct7[6], rd[0], funct7[5:0], rd[4:1], 1'b0};
    wire [20:0] imm_j_raw = {inst_from_imem[31], inst_from_imem[19:12], inst_from_imem[20], inst_from_imem[30:21], 1'b0};
    wire [31:0] imm_u_val = {inst_from_imem[31:12], 12'b0};

    // Sign Extension
    wire [31:0] imm_i = {{20{imm_i_raw[11]}}, imm_i_raw};
    wire [31:0] imm_s = {{20{imm_s_raw[11]}}, imm_s_raw};
    wire [31:0] imm_b = {{19{imm_b_raw[12]}}, imm_b_raw};
    wire [31:0] imm_j = {{11{imm_j_raw[20]}}, imm_j_raw};

    // --- Branch Flags ---
    wire is_branch = (op_code == 7'b11_000_11);
    wire br_eq   = is_branch & (funct3 == 3'b000);
    wire br_ne   = is_branch & (funct3 == 3'b001);
    wire br_lt   = is_branch & (funct3 == 3'b100);
    wire br_ge   = is_branch & (funct3 == 3'b101);
    wire br_ltu  = is_branch & (funct3 == 3'b110);
    wire br_geu  = is_branch & (funct3 == 3'b111);

    // --- Division Detection ---
    wire is_op_reg = (op_code == 7'b01_100_11);
    wire is_mul_div = is_op_reg && (funct7 == 7'd1);
    
    wire op_div  = is_mul_div && (funct3 == 3'b100);
    wire op_divu = is_mul_div && (funct3 == 3'b101);
    wire op_rem  = is_mul_div && (funct3 == 3'b110);
    wire op_remu = is_mul_div && (funct3 == 3'b111);

    // --- Stall Logic ---
    reg [3:0] div_ticks;
    reg stall;

    always @(posedge clk) begin
        if (rst) div_ticks <= 0;
        else if (is_mul_div && (div_ticks < 8)) div_ticks <= div_ticks + 1;
        else div_ticks <= 0;
    end

    always @(*) stall = (is_mul_div && (div_ticks < 8));

    // --- Program Counter ---
    reg [31:0] pc_next, pc_curr;

    always @(posedge clk) begin
        if (rst) pc_curr <= 0;
        else if (!stall) pc_curr <= pc_next;
    end
    assign pc_to_imem = pc_curr;

    // --- Cycle Counter (Required by Testbench) ---
    // CRITICAL: Name 'cycles_current' must be preserved
    reg [31:0] cycles_current;
    always @(posedge clk) begin
        if (rst) cycles_current <= 0;
        else cycles_current <= cycles_current + 1;
    end

    // --- Register File ---
    wire [31:0] rs1_val, rs2_val;
    reg  [31:0] wb_data; 
    reg         wb_enable;

    RegFile rf (
        .clk(clk), .rst(rst), .we(wb_enable & !stall),
        .rd(rd), .rd_data(wb_data),
        .rs1(rs1), .rs2(rs2),
        .rs1_data(rs1_val), .rs2_data(rs2_val)
    );

    // --- CLA Adder ---
    wire [31:0] alu_op_b = is_op_reg ? rs2_val : imm_i;
    wire is_sub = is_op_reg && (funct7 == 7'b0100000) && (funct3 == 3'b000);
    wire [31:0] sum_out;

    cla my_cla (
        .a(rs1_val),
        .b(is_sub ? ~alu_op_b : alu_op_b),
        .cin(is_sub),
        .sum(sum_out)
    );

    // --- Divider ---
    wire signed_div = op_div || op_rem;
    wire [31:0] div_a = (signed_div && rs1_val[31]) ? -rs1_val : rs1_val;
    wire [31:0] div_b = (signed_div && rs2_val[31]) ? -rs2_val : rs2_val;
    wire [31:0] quot_u, rem_u;

    DividerUnsignedPipelined my_div (
        .clk(clk), .rst(rst),
        .i_dividend(div_a), .i_divisor(div_b),
        .o_remainder(rem_u), .o_quotient(quot_u)
    );

    wire [31:0] quot_s = (rs2_val == 0) ? 32'hFFFFFFFF : 
                         ((rs1_val[31] != rs2_val[31]) ? -quot_u : quot_u);
    wire [31:0] rem_s  = (rs1_val[31]) ? -rem_u : rem_u;

    // --- Control Logic ---
    always @(*) begin
        // Signal Defaults
        halt = 0; pc_next = pc_curr + 4;
        wb_enable = 0; wb_data = 0;
        addr_to_dmem = 0; store_data_to_dmem = 0; store_we_to_dmem = 0;

        case (op_code)
            7'b01_101_11: begin // LUI
                wb_enable = 1; wb_data = imm_u_val;
            end

            7'b00_101_11: begin // AUIPC
                wb_enable = 1; wb_data = pc_curr + imm_u_val;
            end

            7'b11_011_11: begin // JAL
                wb_enable = 1; wb_data = pc_curr + 4; 
                pc_next = pc_curr + imm_j;
            end

            7'b11_001_11: begin // JALR
                wb_enable = 1; wb_data = pc_curr + 4; 
                pc_next = (rs1_val + imm_i) & ~1;
            end

            7'b11_000_11: begin // BRANCH
                if      (br_eq  && (rs1_val == rs2_val)) pc_next = pc_curr + imm_b;
                else if (br_ne  && (rs1_val != rs2_val)) pc_next = pc_curr + imm_b;
                else if (br_lt  && ($signed(rs1_val) < $signed(rs2_val))) pc_next = pc_curr + imm_b;
                else if (br_ge  && ($signed(rs1_val) >= $signed(rs2_val))) pc_next = pc_curr + imm_b;
                else if (br_ltu && (rs1_val < rs2_val)) pc_next = pc_curr + imm_b;
                else if (br_geu && (rs1_val >= rs2_val)) pc_next = pc_curr + imm_b;
            end

            7'b00_000_11: begin // LOAD
                wb_enable = 1; 
                addr_to_dmem = rs1_val + imm_i;
                wb_data = load_data_from_dmem;
            end

            7'b01_000_11: begin // STORE
                addr_to_dmem = rs1_val + imm_s;
                store_data_to_dmem = rs2_val;
                store_we_to_dmem = 4'b1111;
            end

            7'b00_100_11: begin // OP-IMM
                wb_enable = 1;
                if (funct3 == 3'b000) wb_data = sum_out; // ADDI
                else if (funct3 == 3'b111) wb_data = rs1_val & imm_i; // ANDI
                else wb_data = 0;
            end

            7'b01_100_11: begin // OP-REG
                wb_enable = 1;
                if (op_div)       wb_data = quot_s;
                else if (op_divu) wb_data = quot_u;
                else if (op_rem)  wb_data = rem_s;
                else if (op_remu) wb_data = rem_u;
                else if (funct3 == 3'b000) wb_data = sum_out; // ADD/SUB
                else wb_data = 0;
            end

            7'b11_100_11: begin // ECALL
                if (inst_from_imem[31:7] == 0) halt = 1;
            end

            default: begin
            end
        endcase
    end
endmodule

module MemorySingleCycle #(
    parameter NUM_WORDS = 8192
) (
  input                    rst,
  input                    clock_mem,
  input      [`REG_SIZE:0] pc_to_imem,
  output reg [`REG_SIZE:0] inst_from_imem,
  input      [`REG_SIZE:0] addr_to_dmem,
  output reg [`REG_SIZE:0] load_data_from_dmem,
  input      [`REG_SIZE:0] store_data_to_dmem,
  input      [        3:0] store_we_to_dmem
);

  reg [`REG_SIZE:0] mem_array[0:NUM_WORDS-1];

  initial begin
    $readmemh("mem_initial_contents.hex", mem_array);
  end

  // --- LOGIC ÁNH X? ??A CH? (ADDRESS MAPPING FIX) ---
  // File hex dùng @40 (Index 64) thay vì @10 (Index 16).
  // Ta c?n c?ng bù 48 (decimal) vào index cho m?i ??a ch? >= 0x40.
  
  function [31:0] get_real_index;
    input [31:0] byte_addr;
    reg [31:0] word_idx;
    begin
        word_idx = byte_addr >> 2; // Chia 4 ?? l?y index t? byte address
        if (byte_addr >= 32'h40) begin
            get_real_index = word_idx + 32'd48; // C?ng ?? l?ch (64 - 16 = 48)
        end else begin
            get_real_index = word_idx;
        end
    end
  endfunction

  wire [31:0] idx_imem;
  wire [31:0] idx_dmem;

  assign idx_imem = get_real_index(pc_to_imem);
  assign idx_dmem = get_real_index(addr_to_dmem);

  // --- MEMORY ACCESS ---
  
  // 1. Instruction Fetch
  always @(posedge clock_mem) begin
    inst_from_imem <= mem_array[idx_imem];
  end

  // 2. Data Access (Load/Store)
  always @(negedge clock_mem) begin
    // Store
    if (store_we_to_dmem[0]) mem_array[idx_dmem][7:0]   <= store_data_to_dmem[7:0];
    if (store_we_to_dmem[1]) mem_array[idx_dmem][15:8]  <= store_data_to_dmem[15:8];
    if (store_we_to_dmem[2]) mem_array[idx_dmem][23:16] <= store_data_to_dmem[23:16];
    if (store_we_to_dmem[3]) mem_array[idx_dmem][31:24] <= store_data_to_dmem[31:24];
    
    // Load
    load_data_from_dmem <= mem_array[idx_dmem];
  end

endmodule

module Processor (
    input  clock_proc,
    input  clock_mem,
    input  rst,
    output halt
);
  wire [`REG_SIZE:0] pc_to_imem, inst_from_imem, mem_data_addr, mem_data_loaded_value, mem_data_to_write;
  wire [        3:0] mem_data_we;
  wire [(8*32)-1:0] test_case;

  // CRITICAL: Instance names 'memory' and 'datapath' are required by testbench
  MemorySingleCycle #(
      .NUM_WORDS(8192)
  ) memory (
    .rst                 (rst),
    .clock_mem           (clock_mem),
    .pc_to_imem          (pc_to_imem),
    .inst_from_imem      (inst_from_imem),
    .addr_to_dmem        (mem_data_addr),
    .load_data_from_dmem (mem_data_loaded_value),
    .store_data_to_dmem  (mem_data_to_write),
    .store_we_to_dmem    (mem_data_we)
  );

  DatapathMultiCycle datapath (
    .clk                 (clock_proc),
    .rst                 (rst),
    .pc_to_imem          (pc_to_imem),
    .inst_from_imem      (inst_from_imem),
    .addr_to_dmem        (mem_data_addr),
    .store_data_to_dmem  (mem_data_to_write),
    .store_we_to_dmem    (mem_data_we),
    .load_data_from_dmem (mem_data_loaded_value),
    .halt                (halt)
  );
endmodule
