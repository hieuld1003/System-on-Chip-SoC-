`timescale 1ns / 1ps

module processor_tb;

    // 1. Inputs/Outputs
    reg clock_proc;
    reg clock_mem;
    reg rst;
    wire halt;

    // 2. Instantiate Processor
    Processor dut (
        .clock_proc(clock_proc),
        .clock_mem(clock_mem),
        .rst(rst),
        .halt(halt)
    );

    // 3. Clock Generation (L?ch pha nh? ?? bài yêu c?u)
    initial begin
        clock_proc = 0;
        clock_mem = 0;
        forever begin
            #2 clock_proc = 1;
            #2 clock_mem = 1;
            #2 clock_proc = 0;
            #2 clock_mem = 0;
        end
    end

    // 4. Test Logic
    integer i;
    initial begin
        $display("Starting Single Cycle Simulation...");
        rst = 1;
        #20;            
        rst = 0;        
        
        // Ch?y cho ??n khi Halt ho?c quá 2000 chu k?
        wait(halt || (dut.datapath.cycles_current > 2000));

        if (halt) $display("\nSUCCESS: Processor Halted.");
        else      $display("\nFAILURE: Timeout (Infinite Loop).");

        // --- In giá tr? Register File ---
        $display("\n--- Final Register File State ---");
        for (i = 0; i < 32; i = i + 1) begin
            if (i % 4 == 0) $write("\n x%02d: ", i);
            $write("%h  ", dut.datapath.rf.regs[i]);
        end
        $display("\n");
        $finish;
    end

    // 5. Instruction Trace (Theo dõi t?ng l?nh)
    always @(posedge clock_proc) begin
        if (!rst) begin
            $display("Time: %4d | PC: %h | Inst: %h | Halt: %b", 
                     $time, 
                     dut.datapath.pc_to_imem,
                     dut.datapath.inst_from_imem,
                     halt);
        end
    end

endmodule