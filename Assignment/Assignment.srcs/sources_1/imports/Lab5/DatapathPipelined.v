`timescale 1ns / 1ns

`include "cla.v"
`include "DividerUnsignedPipelined.v"

`define REG_SIZE 31

// --- REGISTER FILE ---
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
    localparam N = 32;
    reg [`REG_SIZE:0] regs[0:N-1];
    integer i;

    // Async Read
    assign rs1_data = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rs2_data = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

    // Sync Write
    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < N; i = i + 1) regs[i] <= 32'd0;
        end else if (we && (rd != 5'd0)) begin
            regs[rd] <= rd_data;
        end
    end
endmodule

// --- PIPELINED DATAPATH ---
module DatapathPipelined (
    input                    clk,
    input                    rst,
    output reg               halt,
    output     [`REG_SIZE:0] pc_to_imem,
    input      [`REG_SIZE:0] inst_from_imem,
    output     [`REG_SIZE:0] addr_to_dmem,
    input      [`REG_SIZE:0] load_data_from_dmem,
    output     [`REG_SIZE:0] store_data_to_dmem,
    output     [        3:0] store_we_to_dmem
);
    // Cycle Counter
    reg [31:0] cycles_current;
    always @(posedge clk) begin
        if (rst) cycles_current <= 0;
        else cycles_current <= cycles_current + 1;
    end

    // ==========================================
    // 1. IF STAGE (Instruction Fetch)
    // ==========================================
    reg  [31:0] pc_current;
    wire [31:0] pc_next;
    wire stall_pipeline; 
    wire flush_branch;  

    always @(posedge clk) begin
        if (rst) pc_current <= 0;
        else if (!stall_pipeline) pc_current <= pc_next;
    end
    assign pc_to_imem = pc_current;
    
    wire [31:0] if_pc_plus_4 = pc_current + 4;

    // IF/ID Pipeline Register
    reg [31:0] if_id_pc;
    reg [31:0] if_id_inst;

    always @(posedge clk) begin
        if (rst || flush_branch) begin
            if_id_pc   <= 0;
            if_id_inst <= 0; // NOP
        end else if (!stall_pipeline) begin
            if_id_pc   <= pc_current;
            if_id_inst <= inst_from_imem;
        end
    end

    // ==========================================
    // 2. ID STAGE (Instruction Decode)
    // ==========================================
    wire [31:0] id_inst = if_id_inst;
    wire [6:0]  opcode = id_inst[6:0];
    wire [4:0]  rd     = id_inst[11:7];
    wire [2:0]  funct3 = id_inst[14:12];
    wire [4:0]  rs1    = id_inst[19:15];
    wire [4:0]  rs2    = id_inst[24:20];
    wire [6:0]  funct7 = id_inst[31:25];

    // Imm Generation
    wire [31:0] imm_i = {{20{id_inst[31]}}, id_inst[31:20]};
    wire [31:0] imm_s = {{20{id_inst[31]}}, id_inst[31:25], id_inst[11:7]};
    wire [31:0] imm_b = {{19{id_inst[31]}}, id_inst[31], id_inst[7], id_inst[30:25], id_inst[11:8], 1'b0};
    wire [31:0] imm_j = {{11{id_inst[31]}}, id_inst[31], id_inst[19:12], id_inst[20], id_inst[30:21], 1'b0};
    wire [31:0] imm_u = {id_inst[31:12], 12'b0};

    // Control Unit Signals
    wire is_load  = (opcode == 7'b00_000_11);
    wire is_store = (opcode == 7'b01_000_11);
    wire is_branch= (opcode == 7'b11_000_11);
    wire is_jal   = (opcode == 7'b11_011_11);
    wire is_jalr  = (opcode == 7'b11_001_11);
    wire is_lui   = (opcode == 7'b01_101_11);
    wire is_auipc = (opcode == 7'b00_101_11);
    wire is_op_imm= (opcode == 7'b00_100_11);
    wire is_op_reg= (opcode == 7'b01_100_11);
    wire is_system= (opcode == 7'b11_100_11); 

    // Signals for Stall/Forwarding
    wire uses_rs1 = is_load | is_store | is_branch | is_jalr | is_op_imm | is_op_reg;
    wire uses_rs2 = is_store | is_branch | is_op_reg;

    wire id_reg_write = is_load | is_lui | is_auipc | is_jal | is_jalr | is_op_imm | is_op_reg;
    wire id_mem_read  = is_load;
    wire id_mem_write = is_store;
    
    always @(*) halt = (is_system && (id_inst[31:7] == 0));

    // Register File Instance
    wire [31:0] rf_rs1_data, rf_rs2_data; // Raw output from RF
    wire [31:0] wb_write_data; 
    wire [4:0]  wb_rd;         
    wire        wb_reg_write;  

    RegFile rf (
        .clk(clk), .rst(rst), .we(wb_reg_write),
        .rd(wb_rd), .rd_data(wb_write_data),
        .rs1(rs1), .rs2(rs2),
        .rs1_data(rf_rs1_data), .rs2_data(rf_rs2_data)
    );

    // --- WB-to-ID FORWARDING (FIXED) ---
    // If the instruction in WB stage is writing to rs1/rs2, use that data immediately
    wire [31:0] id_rs1_data = (wb_reg_write && (wb_rd != 0) && (wb_rd == rs1)) ? wb_write_data : rf_rs1_data;
    wire [31:0] id_rs2_data = (wb_reg_write && (wb_rd != 0) && (wb_rd == rs2)) ? wb_write_data : rf_rs2_data;

    // --- HAZARD DETECTION UNIT (Load-Use) ---
    reg id_ex_mem_read; 
    reg [4:0] id_ex_rd;
    // Stall if EX instruction is a Load AND checks against valid source registers
    assign stall_pipeline = id_ex_mem_read && ( (uses_rs1 && (id_ex_rd == rs1)) || (uses_rs2 && (id_ex_rd == rs2)) );

    // ID/EX Pipeline Registers
    reg [31:0] id_ex_pc, id_ex_rs1_data, id_ex_rs2_data, id_ex_imm;
    reg [4:0]  id_ex_rs1, id_ex_rs2; 
    reg [2:0]  id_ex_funct3;
    reg [6:0]  id_ex_funct7;
    
    reg id_ex_reg_write, id_ex_mem_write, id_ex_is_branch, id_ex_is_jal, id_ex_is_jalr;
    reg id_ex_is_lui, id_ex_is_auipc, id_ex_is_op_reg, id_ex_is_op_imm;
    reg id_ex_is_load, id_ex_is_store;

    wire div_stall; // Declared later
    
    always @(posedge clk) begin
        if (rst || stall_pipeline || flush_branch || div_stall) begin
            // NOP / Flush
            id_ex_reg_write <= 0; id_ex_mem_write <= 0; id_ex_mem_read <= 0;
            id_ex_is_branch <= 0; id_ex_is_jal <= 0; id_ex_is_jalr <= 0;
            id_ex_rd <= 0;
            id_ex_is_load <= 0; id_ex_is_store <= 0;
            // Clear data for debug cleanliness
            id_ex_pc <= 0; id_ex_rs1 <= 0; id_ex_rs2 <= 0; id_ex_rs1_data <= 0; id_ex_rs2_data <= 0;
        end else begin
            id_ex_pc <= if_id_pc;
            id_ex_rs1_data <= id_rs1_data; // Use forwarded data
            id_ex_rs2_data <= id_rs2_data; // Use forwarded data
            id_ex_rs1 <= rs1;
            id_ex_rs2 <= rs2;
            id_ex_rd  <= rd;
            id_ex_funct3 <= funct3;
            id_ex_funct7 <= funct7;
            
            id_ex_reg_write <= id_reg_write;
            id_ex_mem_read  <= id_mem_read;
            id_ex_mem_write <= id_mem_write;
            id_ex_is_branch <= is_branch;
            id_ex_is_jal    <= is_jal;
            id_ex_is_jalr   <= is_jalr;
            id_ex_is_lui    <= is_lui;
            id_ex_is_auipc  <= is_auipc;
            id_ex_is_op_reg <= is_op_reg;
            id_ex_is_op_imm <= is_op_imm;
            id_ex_is_load   <= is_load;
            id_ex_is_store  <= is_store;
            
            if (is_store) id_ex_imm <= imm_s;
            else if (is_branch) id_ex_imm <= imm_b;
            else if (is_jal) id_ex_imm <= imm_j;
            else if (is_lui || is_auipc) id_ex_imm <= imm_u;
            else id_ex_imm <= imm_i;
        end
    end

    // ==========================================
    // 3. EX STAGE (Execute)
    // ==========================================
    
    // --- FORWARDING UNIT ---
    reg [1:0] forward_a, forward_b;
    reg ex_mem_reg_write, mem_wb_reg_write; 
    reg [4:0] ex_mem_rd, mem_wb_rd;
    
    always @(*) begin
        forward_a = 2'b00;
        forward_b = 2'b00;

        // EX Hazard (Forward from MEM stage)
        if (ex_mem_reg_write && (ex_mem_rd != 0) && (ex_mem_rd == id_ex_rs1)) forward_a = 2'b10;
        // MEM Hazard (Forward from WB stage)
        else if (mem_wb_reg_write && (mem_wb_rd != 0) && (mem_wb_rd == id_ex_rs1)) forward_a = 2'b01;

        if (ex_mem_reg_write && (ex_mem_rd != 0) && (ex_mem_rd == id_ex_rs2)) forward_b = 2'b10;
        else if (mem_wb_reg_write && (mem_wb_rd != 0) && (mem_wb_rd == id_ex_rs2)) forward_b = 2'b01;
    end

    reg [31:0] ex_mem_alu_res, mem_wb_data;
    wire [31:0] alu_in_a = (forward_a == 2'b00) ? id_ex_rs1_data :
                           (forward_a == 2'b10) ? ex_mem_alu_res : mem_wb_data;
    
    wire [31:0] forwarded_rs2 = (forward_b == 2'b00) ? id_ex_rs2_data :
                                (forward_b == 2'b10) ? ex_mem_alu_res : mem_wb_data;
                                
    wire [31:0] alu_in_b = (id_ex_is_op_imm || id_ex_is_load || id_ex_is_store || id_ex_is_jalr || id_ex_is_lui || id_ex_is_auipc) ? 
                            id_ex_imm : forwarded_rs2;

    // --- ALU ---
    wire [31:0] cla_sum;
    wire        use_sub = (id_ex_is_branch) || (id_ex_is_op_reg && id_ex_funct3 == 3'b000 && id_ex_funct7[5]);
    wire [31:0] cla_b   = use_sub ? ~alu_in_b : alu_in_b;
    
    cla u_cla (.a(alu_in_a), .b(cla_b), .cin(use_sub), .sum(cla_sum));
    
    wire [31:0] sll_res = alu_in_a << alu_in_b[4:0];
    wire [31:0] srl_res = alu_in_a >> alu_in_b[4:0];
    wire [31:0] sra_res = $signed(alu_in_a) >>> alu_in_b[4:0];
    wire [31:0] xor_res = alu_in_a ^ alu_in_b;
    wire [31:0] or_res  = alu_in_a | alu_in_b;
    wire [31:0] and_res = alu_in_a & alu_in_b;
    wire slt_res = ($signed(alu_in_a) < $signed(alu_in_b));
    wire sltu_res = (alu_in_a < alu_in_b);

    // --- DIVIDER (FIXED STALL TIMING) ---
    wire is_div_op = id_ex_is_op_reg && (id_ex_funct7 == 7'd1);
    reg [3:0] div_counter;
    
    // Combinational Stall: must stall immediately when div enters EX
    assign div_stall = is_div_op && (div_counter < 8);
    
    always @(posedge clk) begin
        if (rst) begin
            div_counter <= 0;
        end else begin
            if (is_div_op && div_counter < 8) div_counter <= div_counter + 1;
            else div_counter <= 0;
        end
    end

    wire [31:0] div_quo, div_rem;
    wire [31:0] div_a = (id_ex_funct3[2] == 0 && alu_in_a[31]) ? -alu_in_a : alu_in_a;
    wire [31:0] div_b = (id_ex_funct3[2] == 0 && forwarded_rs2[31]) ? -forwarded_rs2 : forwarded_rs2;
    wire [31:0] u_quo, u_rem;
    
    DividerUnsignedPipelined div_mod (
        .clk(clk), .rst(rst),
        .i_dividend(div_a), .i_divisor(div_b),
        .o_remainder(u_rem), .o_quotient(u_quo)
    );
    
    wire [31:0] s_quo = (alu_in_a[31] != forwarded_rs2[31]) ? -u_quo : u_quo;
    wire [31:0] s_rem = (alu_in_a[31]) ? -u_rem : u_rem;
    
    reg [31:0] div_final_res;
    always @(*) begin
        case(id_ex_funct3)
            3'b100: div_final_res = (forwarded_rs2 == 0) ? -1 : (alu_in_a == 32'h80000000 && forwarded_rs2 == -1) ? 32'h80000000 : s_quo;
            3'b101: div_final_res = u_quo;
            3'b110: div_final_res = (forwarded_rs2 == 0) ? alu_in_a : (alu_in_a == 32'h80000000 && forwarded_rs2 == -1) ? 0 : s_rem;
            3'b111: div_final_res = u_rem;
            default: div_final_res = 0;
        endcase
    end

    // ALU Result Mux
    reg [31:0] alu_result;
    always @(*) begin
        if (id_ex_is_lui) alu_result = id_ex_imm;
        else if (id_ex_is_auipc) alu_result = id_ex_pc + id_ex_imm;
        else if (id_ex_is_jal || id_ex_is_jalr) alu_result = id_ex_pc + 4;
        else if (is_div_op) alu_result = div_final_res;
        else begin
            case(id_ex_funct3)
                3'b000: alu_result = cla_sum;
                3'b001: alu_result = sll_res;
                3'b010: alu_result = {31'b0, slt_res};
                3'b011: alu_result = {31'b0, sltu_res};
                3'b100: alu_result = xor_res;
                3'b101: alu_result = (id_ex_funct7[5]) ? sra_res : srl_res;
                3'b110: alu_result = or_res;
                3'b111: alu_result = and_res;
                default: alu_result = 0;
            endcase
        end
    end

    // Branch Logic
    reg branch_taken;
    always @(*) begin
        case(id_ex_funct3)
            3'b000: branch_taken = (alu_in_a == forwarded_rs2);
            3'b001: branch_taken = (alu_in_a != forwarded_rs2);
            3'b100: branch_taken = ($signed(alu_in_a) < $signed(forwarded_rs2));
            3'b101: branch_taken = ($signed(alu_in_a) >= $signed(forwarded_rs2));
            3'b110: branch_taken = (alu_in_a < forwarded_rs2);
            3'b111: branch_taken = (alu_in_a >= forwarded_rs2);
            default: branch_taken = 0;
        endcase
    end
    
    assign flush_branch = (id_ex_is_branch && branch_taken) || id_ex_is_jal || id_ex_is_jalr;

    wire [31:0] branch_target = id_ex_pc + id_ex_imm;
    wire [31:0] jalr_target   = (alu_in_a + id_ex_imm) & ~1;
    
    assign pc_next = (id_ex_is_branch && branch_taken) ? branch_target :
                     (id_ex_is_jal) ? branch_target :
                     (id_ex_is_jalr) ? jalr_target :
                     (if_pc_plus_4);

    // EX/MEM Pipeline Register
    reg ex_mem_mem_read, ex_mem_mem_write;
    reg [31:0] ex_mem_store_data;
    
    always @(posedge clk) begin
        if (rst || div_stall) begin
            ex_mem_reg_write <= 0; ex_mem_mem_read <= 0; ex_mem_mem_write <= 0;
            ex_mem_rd <= 0; ex_mem_alu_res <= 0; ex_mem_store_data <= 0;
        end else begin
            ex_mem_reg_write <= id_ex_reg_write;
            ex_mem_mem_read  <= id_ex_mem_read;
            ex_mem_mem_write <= id_ex_mem_write;
            ex_mem_rd        <= id_ex_rd;
            ex_mem_alu_res   <= alu_result;
            ex_mem_store_data<= forwarded_rs2;
        end
    end
    
    reg [2:0] ex_mem_funct3;
    always @(posedge clk) if (!rst && !div_stall) ex_mem_funct3 <= id_ex_funct3;

    // ==========================================
    // 4. MEM STAGE (Memory Access)
    // ==========================================
    assign addr_to_dmem = ex_mem_alu_res;
    
    reg [31:0] dmem_wdata;
    reg [3:0]  dmem_we;
    always @(*) begin
        dmem_we = 0; dmem_wdata = 0;
        if (ex_mem_mem_write) begin
            case(ex_mem_funct3)
                3'b000: begin // SB
                    dmem_we = 4'b0001 << ex_mem_alu_res[1:0];
                    dmem_wdata = ex_mem_store_data << (ex_mem_alu_res[1:0]*8);
                end
                3'b001: begin // SH
                    dmem_we = 4'b0011 << ex_mem_alu_res[1:0];
                    dmem_wdata = ex_mem_store_data << (ex_mem_alu_res[1:0]*8);
                end
                3'b010: begin // SW
                    dmem_we = 4'b1111;
                    dmem_wdata = ex_mem_store_data;
                end
                default: dmem_we = 0;
            endcase
        end
    end
    assign store_data_to_dmem = dmem_wdata;
    assign store_we_to_dmem   = dmem_we;

    // MEM/WB Pipeline Register
    reg mem_wb_mem_read;
    reg [31:0] mem_wb_alu_res, mem_wb_load_data;
    reg [2:0] mem_wb_funct3;

    always @(posedge clk) begin
        if (rst) begin
            mem_wb_reg_write <= 0; mem_wb_mem_read <= 0;
            mem_wb_rd <= 0; mem_wb_alu_res <= 0; mem_wb_load_data <= 0;
        end else begin
            mem_wb_reg_write <= ex_mem_reg_write;
            mem_wb_mem_read  <= ex_mem_mem_read;
            mem_wb_rd        <= ex_mem_rd;
            mem_wb_alu_res   <= ex_mem_alu_res;
            mem_wb_load_data <= load_data_from_dmem;
            mem_wb_funct3    <= ex_mem_funct3;
        end
    end

    // ==========================================
    // 5. WB STAGE (Write Back)
    // ==========================================
    reg [31:0] load_val_processed;
    wire [31:0] raw_load = mem_wb_load_data >> (mem_wb_alu_res[1:0]*8);

    always @(*) begin
        case(mem_wb_funct3)
            3'b000: load_val_processed = {{24{raw_load[7]}}, raw_load[7:0]};   // LB
            3'b001: load_val_processed = {{16{raw_load[15]}}, raw_load[15:0]}; // LH
            3'b010: load_val_processed = mem_wb_load_data;                     // LW
            3'b100: load_val_processed = {24'b0, raw_load[7:0]};               // LBU
            3'b101: load_val_processed = {16'b0, raw_load[15:0]};              // LHU
            default: load_val_processed = mem_wb_load_data;
        endcase
    end

    assign wb_rd = mem_wb_rd;
    assign wb_reg_write = mem_wb_reg_write;
    assign wb_write_data = (mem_wb_mem_read) ? load_val_processed : mem_wb_alu_res;
    assign mem_wb_data = wb_write_data; 

endmodule

// Helper Module for Memory Interface
module MemorySingleCycle #(parameter NUM_WORDS = 8192) (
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
      // Try local path first, then fallback (handy for different sims)
      $readmemh("mem_initial_contents.hex", mem_array); 
  end

  localparam AddrMsb = $clog2(NUM_WORDS) + 1;
  localparam AddrLsb = 2;
  always @(*) inst_from_imem = mem_array[{pc_to_imem[AddrMsb:AddrLsb]}];
  
  always @(negedge clock_mem) begin
   if (store_we_to_dmem[0]) mem_array[addr_to_dmem[AddrMsb:AddrLsb]][7:0]   <= store_data_to_dmem[7:0];
   if (store_we_to_dmem[1]) mem_array[addr_to_dmem[AddrMsb:AddrLsb]][15:8]  <= store_data_to_dmem[15:8];
   if (store_we_to_dmem[2]) mem_array[addr_to_dmem[AddrMsb:AddrLsb]][23:16] <= store_data_to_dmem[23:16];
   if (store_we_to_dmem[3]) mem_array[addr_to_dmem[AddrMsb:AddrLsb]][31:24] <= store_data_to_dmem[31:24];
   load_data_from_dmem <= mem_array[{addr_to_dmem[AddrMsb:AddrLsb]}];
  end
endmodule

module Processor (
    input  clk, 
    input  rst,
    input [255:0] test_case, 
    output halt
);
    wire [`REG_SIZE:0] pc_to_imem, inst_from_imem, mem_data_addr, mem_data_loaded_value, mem_data_to_write;
    wire [3:0] mem_data_we;

    MemorySingleCycle #(.NUM_WORDS(8192)) memory (
        .rst(rst),
        .clock_mem(clk), 
        .pc_to_imem(pc_to_imem), .inst_from_imem(inst_from_imem),
        .addr_to_dmem(mem_data_addr), .load_data_from_dmem(mem_data_loaded_value),
        .store_data_to_dmem(mem_data_to_write), .store_we_to_dmem(mem_data_we)
    );

    DatapathPipelined datapath (
        .clk(clk), 
        .rst(rst), 
        .halt(halt),
        .pc_to_imem(pc_to_imem), .inst_from_imem(inst_from_imem),
        .addr_to_dmem(mem_data_addr), .load_data_from_dmem(mem_data_loaded_value),
        .store_data_to_dmem(mem_data_to_write), .store_we_to_dmem(mem_data_we)
    );
endmodule
