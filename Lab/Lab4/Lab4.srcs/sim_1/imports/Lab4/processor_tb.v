`timescale 1ns / 1ps

module processor_tb;

    // 1. Clock and Reset Generation
    reg clock_proc;
    reg clock_mem;
    reg rst;
    wire halt;

    // 2. Instantiate the Processor
    // The Processor module inside your file connects Datapath and Memory internally.
    Processor u_Processor (
        .clock_proc(clock_proc),
        .clock_mem(clock_mem),
        .rst(rst),
        .halt(halt)
    );

    // 3. Clock Generation Logic
    // Processor clock (fast)
    initial begin
        clock_proc = 0;
        forever #5 clock_proc = ~clock_proc; // 10ns period (100 MHz)
    end

    // Memory clock (often inverted or shifted in these designs to avoid race conditions)
    initial begin
        clock_mem = 0;
        // Start offset to ensure setup times, often inverted relative to proc clock
        #2.5; 
        forever #5 clock_mem = ~clock_mem;
    end

    // 4. Test Logic and Monitoring
    integer i;

    initial begin
        // --- Initialization ---
        $display("Starting Simulation...");
        rst = 1;
        #20;            // Hold reset for a few cycles
        rst = 0;        // Release reset
        
        // --- Run Simulation ---
        // Wait for the 'halt' signal or a timeout
        wait(halt || (u_Processor.datapath.cycles_current > 2000));

        // --- Post-Simulation Checks ---
        if (halt) begin
            $display("\nSUCCESS: Processor Halted at cycle %d", u_Processor.datapath.cycles_current);
        end else begin
            $display("\nFAILURE: Timeout reached (Infinite Loop or Stall)");
        end

        // --- Dump Register File Content ---
        $display("\n--- Final Register File State ---");
        // Accessing the internal registers using the hierarchy
        for (i = 0; i < 32; i = i + 1) begin
            // Display 4 registers per row for readability
            if (i % 4 == 0) $write("\n x%02d: ", i);
            $write("%h  ", u_Processor.datapath.rf.regs[i]);
        end
        $display("\n");

        // --- Dump Specific Memory Locations (Optional) ---
        // Example: Check the first few words of data memory (if your program writes there)
        // Adjust indices based on where your test code writes data
        $display("\n--- Check Data Memory (First 4 words) ---");
        $display("Addr 0x00: %h", u_Processor.memory.mem_array[0]);
        $display("Addr 0x01: %h", u_Processor.memory.mem_array[1]);
        $display("Addr 0x02: %h", u_Processor.memory.mem_array[2]);
        $display("Addr 0x03: %h", u_Processor.memory.mem_array[3]);

        $finish;
    end

    // 5. Instruction Trace (Optional but Helpful)
    // Prints the PC and Instruction every cycle to see what is happening
    always @(posedge clock_proc) begin
        if (!rst) begin
            $display("Time: %4d | Cycle: %4d | PC: %h | Inst: %h | Stall: %b | Halt: %b", 
                     $time, 
                     u_Processor.datapath.cycles_current,
                     u_Processor.datapath.pc_curr,
                     u_Processor.datapath.inst_from_imem,
                     u_Processor.datapath.stall,
                     halt);
        end
    end

endmodule