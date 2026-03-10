`timescale 1ns / 1ps

module processor_tb;

    // ==========================================
    // 1. Khai báo tín hi?u
    // ==========================================
    reg clk;
    reg rst;
    reg [255:0] test_case; // Tín hi?u ??u vào test_case (n?u c?n m? r?ng sau này)
    wire halt;             // Tín hi?u d?ng t? Processor

    // Tham s? c?u hình Simulation
    parameter CLK_PERIOD = 10; // Chu k? clock 10ns (100MHz)

    // ==========================================
    // 2. K?t n?i v?i DUT (Device Under Test)
    // ==========================================
    Processor uut (
        .clk(clk),
        .rst(rst),
        .test_case(test_case),
        .halt(halt)
    );

    // ==========================================
    // 3. T?o xung Clock
    // ==========================================
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // ==========================================
    // 4. K?ch b?n Test (Stimulus)
    // ==========================================
    initial begin
        // --- Kh?i t?o ---
        rst = 1;
        test_case = 256'd0;
        
        // --- Reset h? th?ng ---
        $display("==================================================");
        $display("[%t] Simulation Start. Resetting Processor...", $time);
        #(CLK_PERIOD * 5); // Gi? reset trong 5 chu k?
        
        // --- Th? Reset ---
        @(negedge clk); 
        rst = 0;
        $display("[%t] Reset released. Processor running...", $time);

        // --- Ch? tín hi?u Halt ---
        // Ch? ??n khi Processor báo halt (l?nh ecall/system) ho?c h?t th?i gian
        wait(halt);
        
        $display("\n==================================================");
        $display("[%t] HALT signal received. Program Finished Successfully.", $time);
        $display("==================================================");
        
        // D?ng thêm vài chu k? ?? xem waveform ?n ??nh
        #(CLK_PERIOD * 10);
        $finish;
    end

    // ==========================================
    // 5. Watchdog Timer (Ch?ng treo)
    // ==========================================
    initial begin
        // Ch?y t?i ?a 5000 chu k? clock, n?u ch?a xong thì ép d?ng
        // T?ng s? này lên n?u ch??ng trình assembly c?a b?n dài
        repeat (500000) @(posedge clk);
        $display("\n[TIMEOUT] Simulation stopped forcedly after 5000 cycles.");
        $display("Processor might be stuck in a loop.");
        $finish;
    end

    // ==========================================
    // 6. Monitor: Theo dõi Pipeline và Ghi Thanh Ghi
    // ==========================================
    
    // Bi?n integer ?? ??m s? l?nh ?ã hoàn thành
    integer instructions_executed = 0;

    always @(posedge clk) begin
        if (!rst) begin
            // --- Hi?n th? Write Back (Ghi vào thanh ghi) ---
            // Truy c?p tín hi?u n?i b?: uut -> datapath -> các tín hi?u wb_*
            if (uut.datapath.wb_reg_write && (uut.datapath.wb_rd != 0)) begin
                $display("[%t] [WB Stage] Write Register: x%0d = 0x%h (%0d)", 
                         $time, 
                         uut.datapath.wb_rd, 
                         uut.datapath.wb_write_data,
                         $signed(uut.datapath.wb_write_data)); // In c? Hex và Decimal
                instructions_executed = instructions_executed + 1;
            end

            // --- Hi?n th? L?nh ?ang ? IF Stage (PC hi?n t?i) ---
            // Giúp b?n bi?t code ?ang ch?y t?i dòng nào
            // L?u ý: ?ây là PC ?ang n?p, không ph?i PC ?ang th?c thi
            /* Uncomment ?o?n d??i n?u mu?n theo dõi t?ng chu k? fetch l?nh
            $display("[%t] [IF Stage] PC: %h | Inst: %h", 
                     $time, uut.datapath.pc_current, uut.inst_from_imem);
            */
            
            // --- Hi?n th? L?nh Store vào Memory ---
            if (uut.datapath.mem_wb_mem_read) begin
                 // Có th? thêm logic debug load ? ?ây
            end
        end
    end
    
    // Hi?n th? b? ??m chu k? (Cycles) l?y t? module Datapath
    always @(posedge clk) begin
        if (halt) begin
            $display("Total Cycles: %0d", uut.datapath.cycles_current);
            $display("Instructions Completed (WB): %0d", instructions_executed);
            // Tính CPI ??n gi?n
            if (instructions_executed > 0)
                $display("CPI: %f", uut.datapath.cycles_current / instructions_executed);
        end
    end

endmodule