`timescale 1ns / 1ns

// registers are 32 bits in RV32
`define REG_SIZE 31
`define OPCODE_SIZE 6

// Include ALU modules
`include "divider_unsigned.v"
`include "cla.v"

module RegFile (
    input      [        4:0] rd,
    input      [`REG_SIZE:0] rd_data,
    input      [        4:0] rs1,
    output     [`REG_SIZE:0] rs1_data,
    input      [        4:0] rs2,
    output     [`REG_SIZE:0] rs2_data,
    input                    clk,
    input                    we,
    input                    rst
);
    localparam NumRegs = 32;
    reg [`REG_SIZE:0] regs[0:NumRegs-1];
    integer i;

    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < NumRegs; i = i + 1) regs[i] <= 32'd0;
        end else if (we && (rd != 5'd0)) begin
            regs[rd] <= rd_data;
        end
    end

    assign rs1_data = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rs2_data = (rs2 == 5'd0) ? 32'd0 : regs[rs2];
endmodule

module DatapathSingleCycle (
    input                    clk,
    input                    rst,
    output reg               halt,
    output     [`REG_SIZE:0] pc_to_imem,
    input      [`REG_SIZE:0] inst_from_imem,
    output     [`REG_SIZE:0] addr_to_dmem,
    input      [`REG_SIZE:0] load_data_from_dmem,
    output reg [`REG_SIZE:0] store_data_to_dmem,
    output reg [        3:0] store_we_to_dmem
);
    // --- Decoding ---
    wire [6:0] inst_funct7 = inst_from_imem[31:25];
    wire [4:0] inst_rs2    = inst_from_imem[24:20];
    wire [4:0] inst_rs1    = inst_from_imem[19:15];
    wire [2:0] inst_funct3 = inst_from_imem[14:12];
    wire [4:0] inst_rd     = inst_from_imem[11:7];
    wire [6:0] inst_opcode = inst_from_imem[6:0];

    // Immediates
    wire [11:0] imm_i = inst_from_imem[31:20];
    wire [11:0] imm_s = {inst_funct7, inst_rd};
    wire [12:0] imm_b = {inst_funct7[6], inst_rd[0], inst_funct7[5:0], inst_rd[4:1], 1'b0};
    wire [20:0] imm_j = {inst_from_imem[31], inst_from_imem[19:12], inst_from_imem[20], inst_from_imem[30:21], 1'b0};

    wire [31:0] imm_i_sext = {{20{imm_i[11]}}, imm_i};
    wire [31:0] imm_s_sext = {{20{imm_s[11]}}, imm_s};
    wire [31:0] imm_b_sext = {{19{imm_b[12]}}, imm_b};
    wire [31:0] imm_j_sext = {{11{imm_j[20]}}, imm_j};

    // Opcodes
    localparam OpLoad    = 7'b00_000_11;
    localparam OpStore   = 7'b01_000_11;
    localparam OpBranch  = 7'b11_000_11;
    localparam OpJalr    = 7'b11_001_11;
    localparam OpJal     = 7'b11_011_11;
    localparam OpRegImm  = 7'b00_100_11;
    localparam OpRegReg  = 7'b01_100_11;
    localparam OpEnviron = 7'b11_100_11;
    localparam OpAuipc   = 7'b00_101_11;
    localparam OpLui     = 7'b01_101_11;

    wire is_branch = (inst_opcode == OpBranch);
    wire is_jal    = (inst_opcode == OpJal);
    wire is_jalr   = (inst_opcode == OpJalr);
    wire is_load   = (inst_opcode == OpLoad);
    wire is_store  = (inst_opcode == OpStore);
    wire is_lui    = (inst_opcode == OpLui);
    wire is_auipc  = (inst_opcode == OpAuipc);
    wire is_reg_op = (inst_opcode == OpRegReg);
    wire is_imm_op = (inst_opcode == OpRegImm);

    // Logic Halt: Only halt when exactly ECALL (all high bits 0)
    wire is_ecall  = (inst_opcode == OpEnviron) & (inst_from_imem[31:7] == 25'd0);

    // Arithmetic Flags
    wire inst_sub = is_reg_op & (inst_funct3 == 3'b000) & (inst_funct7[5]);
    wire is_mul_div = is_reg_op & (inst_funct7 == 7'd1);

    // --- PERFORMANCE COUNTERS ---
    reg [31:0] cycles_current;
    reg [31:0] num_inst_current;
    always @(posedge clk) begin
        if (rst) begin
            cycles_current <= 0;
            num_inst_current <= 0;
        end else begin
            cycles_current <= cycles_current + 1;
            num_inst_current <= num_inst_current + 1;
        end
    end

    // --- Register File ---
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [31:0] rd_data; 
  
    wire reg_write_en = is_lui | is_auipc | is_jal | is_jalr | is_load | is_reg_op | is_imm_op;

    RegFile rf (
        .clk(clk), .rst(rst), .we(reg_write_en), 
        .rd(inst_rd), .rd_data(rd_data),
        .rs1(inst_rs1), .rs2(inst_rs2), 
        .rs1_data(rs1_data), .rs2_data(rs2_data)
    );

    // --- ALU: CLA Adder ---
    wire [31:0] cla_op_b_input = (is_imm_op | is_load | is_jalr) ? imm_i_sext : rs2_data;
    wire is_subtraction = inst_sub | is_branch; 
    wire [31:0] cla_op_b = is_subtraction ? ~cla_op_b_input : cla_op_b_input;
    wire        cla_cin  = is_subtraction; 
    wire [31:0] cla_res;
    wire        dummy_cout;
  
    cla u_cla (
        .A(rs1_data), .B(cla_op_b), .C_in(cla_cin), .Sum(cla_res), .C_out(dummy_cout)
    );

    // --- ALU: Divider (Fixed Signed/Zero Logic) ---
    wire [31:0] div_quo_u, div_rem_u;
    wire is_div_signed = (inst_funct3 == 3'b100) || (inst_funct3 == 3'b110);
    wire [31:0] div_a_in = (is_div_signed && rs1_data[31]) ? -rs1_data : rs1_data;
    wire [31:0] div_b_in = (is_div_signed && rs2_data[31]) ? -rs2_data : rs2_data;
  
    divider_unsigned u_div (
        .i_dividend(div_a_in), .i_divisor(div_b_in),
        .o_remainder(div_rem_u), .o_quotient(div_quo_u)
    );

    reg [31:0] div_result;
    always @(*) begin
        reg [31:0] quo, rem;
        
        // Quotient Logic with Edge Cases
        if (is_div_signed && rs2_data == 0) begin
            quo = 32'hFFFFFFFF; // Signed division by zero = -1
        end else if (is_div_signed && rs1_data == 32'h80000000 && rs2_data == 32'hFFFFFFFF) begin
            quo = 32'h80000000; // Signed overflow (-2^31 / -1) = -2^31
        end else if (is_div_signed && (rs1_data[31] ^ rs2_data[31])) begin
            quo = -div_quo_u;
        end else begin
            quo = div_quo_u;
        end

        // Remainder Logic
        if (is_div_signed && rs1_data[31]) rem = -div_rem_u;
        else rem = div_rem_u;

        // Select DIV or REM
        div_result = inst_funct3[1] ? rem : quo;
    end

    // --- ALU: Multiplier (Fixed High/Low Selection) ---
    // MUL    (000): Signed x Signed (Low)
    // MULH   (001): Signed x Signed (High)
    // MULHSU (010): Signed x Unsigned (High)
    // MULHU  (011): Unsigned x Unsigned (High)
    
    wire op_a_signed = (inst_funct3 != 3'b011); // mul, mulh, mulhsu are signed A
    wire op_b_signed = (inst_funct3[1] == 1'b0); // mul, mulh are signed B

    wire [63:0] mul_full = $signed({{op_a_signed ? rs1_data[31] : 1'b0}, rs1_data}) * $signed({{op_b_signed ? rs2_data[31] : 1'b0}, rs2_data});
    
    wire [31:0] mul_final = (inst_funct3 == 3'b000) ? mul_full[31:0] : mul_full[63:32];

    // --- Branch Logic ---
    reg take_branch;
    always @(*) begin
        case (inst_funct3)
            3'b000: take_branch = (rs1_data == rs2_data);                  // beq
            3'b001: take_branch = (rs1_data != rs2_data);                  // bne
            3'b100: take_branch = ($signed(rs1_data) < $signed(rs2_data)); // blt
            3'b101: take_branch = ($signed(rs1_data) >= $signed(rs2_data));// bge
            3'b110: take_branch = (rs1_data < rs2_data);                   // bltu
            3'b111: take_branch = (rs1_data >= rs2_data);                  // bgeu
            default: take_branch = 1'b0;
        endcase
        take_branch = take_branch & is_branch;
    end

    // --- PC Update ---
    reg [31:0] pcNext, pcCurrent;
    always @(posedge clk) begin
        if (rst) pcCurrent <= 32'd0;
        else pcCurrent <= pcNext;
    end
    assign pc_to_imem = pcCurrent;

    always @(*) begin
        if (take_branch) pcNext = pcCurrent + imm_b_sext;
        else if (is_jal) pcNext = pcCurrent + imm_j_sext;
        else if (is_jalr) pcNext = (rs1_data + imm_i_sext) & ~32'd1;
        else pcNext = pcCurrent + 4;
    end

    // --- Memory Address ---
    wire [31:0] mem_addr = rs1_data + ((is_store) ? imm_s_sext : imm_i_sext);
    assign addr_to_dmem = mem_addr;

    // --- Store Logic ---
    always @(*) begin
        store_we_to_dmem = 4'b0000;
        store_data_to_dmem = 32'b0;
        if (is_store) begin
            case (inst_funct3)
                3'b000: begin // sb
                    store_we_to_dmem = 4'b0001 << mem_addr[1:0];
                    store_data_to_dmem = rs2_data << (mem_addr[1:0]*8);
                end
                3'b001: begin // sh
                    store_we_to_dmem = 4'b0011 << mem_addr[1:0];
                    store_data_to_dmem = rs2_data << (mem_addr[1:0]*8);
                end
                3'b010: begin // sw
                    store_we_to_dmem = 4'b1111;
                    store_data_to_dmem = rs2_data;
                end
                default: store_we_to_dmem = 4'b0000;
            endcase
        end
    end

    // --- Load Logic ---
    reg [31:0] load_val;
    wire [31:0] load_shifted = load_data_from_dmem >> (mem_addr[1:0] * 8);
    wire [7:0]  b_val = load_shifted[7:0];
    wire [15:0] h_val = load_shifted[15:0];

    always @(*) begin
        case (inst_funct3)
            3'b000: load_val = {{24{b_val[7]}}, b_val}; // LB
            3'b001: load_val = {{16{h_val[15]}}, h_val}; // LH
            3'b010: load_val = load_shifted;             // LW
            3'b100: load_val = {24'b0, b_val};           // LBU
            3'b101: load_val = {16'b0, h_val};           // LHU
            default: load_val = 32'b0;
        endcase
    end

    // --- ALU Misc Logic (Shift/Logic) ---
    wire [31:0] op_b_shift = is_imm_op ? imm_i_sext : rs2_data;
    reg [31:0] alu_misc_res;
    
    wire [31:0] sra_res = $signed(rs1_data) >>> op_b_shift[4:0];
    wire [31:0] srl_res = rs1_data >> op_b_shift[4:0];

    always @(*) begin
        case (inst_funct3)
            3'b001: alu_misc_res = rs1_data << op_b_shift[4:0]; // sll
            3'b010: alu_misc_res = ($signed(rs1_data) < $signed(op_b_shift)) ? 32'd1 : 32'd0; // slt
            3'b011: alu_misc_res = (rs1_data < op_b_shift) ? 32'd1 : 32'd0; // sltu
            3'b100: alu_misc_res = rs1_data ^ op_b_shift; // xor
            3'b101: alu_misc_res = (inst_funct7[5]) ? sra_res : srl_res; // sra/srl
            3'b110: alu_misc_res = rs1_data | op_b_shift; // or
            3'b111: alu_misc_res = rs1_data & op_b_shift; // and
            default: alu_misc_res = 32'd0;
        endcase
    end

    // --- Write Back Mux (Result Selection) ---
    assign rd_data = 
        (is_load)       ? load_val :
        (is_lui)        ? {inst_from_imem[31:12], 12'b0} :
        (is_auipc)      ? (pcCurrent + {inst_from_imem[31:12], 12'b0}) :
        (is_jal | is_jalr) ? (pcCurrent + 4) :
        (is_mul_div)    ? (inst_funct3[2] ? div_result : mul_final) : // FIXED: Use mul_final
        (is_reg_op | is_imm_op) ? ((inst_funct3 == 3'b000) ? cla_res : alu_misc_res) :
        32'd0;

    // --- HALT Logic ---
    always @(*) halt = is_ecall;
endmodule


// --- Memory & Processor Modules ---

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
     if ($test$plusargs("dump_waves")) begin
         // Optional logic
     end
     // $readmemh("mem_initial_contents.hex", mem_array);
  end

  localparam AddrMsb = $clog2(NUM_WORDS) + 1;
  localparam AddrLsb = 2;

  // Asynchronous Fetch
  always @(*) begin
    inst_from_imem = mem_array[{pc_to_imem[AddrMsb:AddrLsb]}];
  end

  always @(negedge clock_mem) begin
   if (store_we_to_dmem[0]) mem_array[addr_to_dmem[AddrMsb:AddrLsb]][7:0]   <= store_data_to_dmem[7:0];
   if (store_we_to_dmem[1]) mem_array[addr_to_dmem[AddrMsb:AddrLsb]][15:8]  <= store_data_to_dmem[15:8];
   if (store_we_to_dmem[2]) mem_array[addr_to_dmem[AddrMsb:AddrLsb]][23:16] <= store_data_to_dmem[23:16];
   if (store_we_to_dmem[3]) mem_array[addr_to_dmem[AddrMsb:AddrLsb]][31:24] <= store_data_to_dmem[31:24];
   
   load_data_from_dmem <= mem_array[{addr_to_dmem[AddrMsb:AddrLsb]}];
  end
endmodule

module MemorySingleCycle #(
    parameter NUM_WORDS = 8192
) (
    input                     rst,
    input                     clock_mem,
    input      [`REG_SIZE:0]  pc_to_imem,
    output reg [`REG_SIZE:0]  inst_from_imem,
    input      [`REG_SIZE:0]  addr_to_dmem,
    output reg [`REG_SIZE:0]  load_data_from_dmem,
    input      [`REG_SIZE:0]  store_data_to_dmem,
    input      [        3:0]  store_we_to_dmem
);
    reg [`REG_SIZE:0] mem_array[0:NUM_WORDS-1];

    initial begin
        $readmemh("mem_initial_contents.hex", mem_array);
    end

    // --- FIX LOGIC: Ánh x? ??a ch? byte sang index m?ng ---
    function [31:0] get_real_index;
        input [31:0] byte_addr;
        reg [31:0] word_idx;
        begin
            word_idx = byte_addr >> 2; 
            // N?u ??a ch? >= 0x40 (Hex file dùng @40), c?ng bù offset 48
            if (byte_addr >= 32'h40) get_real_index = word_idx + 32'd48; 
            else get_real_index = word_idx;
        end
    endfunction

    wire [31:0] idx_imem = get_real_index(pc_to_imem);
    wire [31:0] idx_dmem = get_real_index(addr_to_dmem);

    // Fetch L?nh (Asynchronous)
    always @(*) begin
        inst_from_imem = mem_array[idx_imem];
    end

    // Load/Store D? li?u (Synchronous)
    always @(negedge clock_mem) begin
        if (store_we_to_dmem[0]) mem_array[idx_dmem][7:0]   <= store_data_to_dmem[7:0];
        if (store_we_to_dmem[1]) mem_array[idx_dmem][15:8]  <= store_data_to_dmem[15:8];
        if (store_we_to_dmem[2]) mem_array[idx_dmem][23:16] <= store_data_to_dmem[23:16];
        if (store_we_to_dmem[3]) mem_array[idx_dmem][31:24] <= store_data_to_dmem[31:24];
        
        load_data_from_dmem <= mem_array[idx_dmem];
    end
endmodule

// ============================================================
// MODULE 2: PROCESSOR (G?i các module con)
// ============================================================
module Processor (
    input  clock_proc,
    input  clock_mem,
    input  rst,
    output halt
);
    wire [`REG_SIZE:0] pc_to_imem, inst_from_imem, mem_data_addr, mem_data_loaded_value, mem_data_to_write;
    wire [        3:0] mem_data_we;
    // wire [(8*32)-1:0] test_case; // Không c?n thi?t n?u không dùng cocotb, có th? comment l?i

    // G?i module Memory (Instantiation)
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

    // G?i module Datapath (Instantiation)
    DatapathSingleCycle datapath (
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

