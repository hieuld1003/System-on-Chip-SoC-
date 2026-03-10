`timescale 1ns / 1ps

module ex2_tb;

    // --- Inputs ---
    reg CLK100MHZ;
    reg [3:0] BTN;
    reg [1:0] SW;

    // --- Outputs ---
    wire [2:0] A_RGB;
    wire [2:0] B_RGB;
    wire [3:0] SEG_A;
    wire [3:0] SEG_B;
    wire [3:0] SEG_C;
    wire [3:0] SEG_D;

    // --- Instantiate the Unit Under Test (UUT) ---
    ex2_top uut (
        .CLK100MHZ(CLK100MHZ),
        .BTN(BTN),
        .SW(SW),
        .A_RGB(A_RGB),
        .B_RGB(B_RGB),
        .SEG_A(SEG_A),
        .SEG_B(SEG_B),
        .SEG_C(SEG_C),
        .SEG_D(SEG_D)
    );

    // --- Clock Generator (100MHz = 10ns period) ---
    localparam CLK_PERIOD = 10;
    initial begin
        CLK100MHZ = 0;
        forever #(CLK_PERIOD / 2) CLK100MHZ = ~CLK100MHZ;
    end

    // --- ??nh ngh?a th?i gian mô ph?ng ---
    // 1 tick = 1000ns (ph?i kh?p v?i MAX_COUNT = 100 trong clock_divider)
    localparam TICK_TIME = 1000; 

    // --- Stimulus (Ph?n k?ch b?n ?ã rút ng?n) ---
    initial begin
        $display("--- B?t ??u mô ph?ng Testbench (T?c ?? nhanh) ---");
        
        // 1. Kh?i t?o giá tr? ban ??u
        SW = 2'b00;  // SW[1]=0 (No Reset), SW[0]=0 (Mode 1)
        BTN = 4'b0000;
        
        // 2. Áp d?ng Reset (SW[1])
        $display("At time %t: Kích ho?t Reset.", $time);
        SW = 2'b10; // SW[1] = 1 (Reset), SW[0] = 0 (Mode 1)
        #(100);     // Gi? reset trong 100ns (v?n nh? c?)
        
        $display("At time %t: Nh? Reset. B?t ??u Effect 1 (Scroll)...", $time);
        SW = 2'b00; // SW[1] = 0 (Nh? Reset), SW[0] = 0 (Mode 1)
        
        // Ch? Effect 1 ch?y 1.5 giây (t??ng ???ng 6 ticks)
        // 1.5s / 0.25s = 6 ticks
        #(6 * TICK_TIME); // 6 * 1000ns = 6,000 ns
        
        // 3. Chuy?n sang Effect 2 (Bounce)
        $display("At time %t: Chuy?n sang Effect 2 (Bounce).", $time);
        SW = 2'b01; // SW[1] = 0, SW[0] = 1 (Mode 2)
        
        // Ch? Effect 2 ch?y 2 giây (t??ng ???ng 8 ticks)
        // 2.0s / 0.25s = 8 ticks
        #(8 * TICK_TIME); // 8 * 1000ns = 8,000 ns
        
        // 4. Reset gi?a ch?ng
        $display("At time %t: Ki?m tra Reset gi?a ch?ng (trong Mode 2).", $time);
        SW = 2'b11; // Kích ho?t Reset (SW[1]=1)
        #(100);
        SW = 2'b01; // Nh? Reset (v?n ? Mode 2)
        
        // Ch? 1 giây n?a (t??ng ???ng 4 ticks)
        // 1.0s / 0.25s = 4 ticks
        #(4 * TICK_TIME); // 4 * 1000ns = 4,000 ns

        // 5. K?t thúc
        $display("At time %t: Mô ph?ng hoàn t?t.", $time);
        $finish;
    end
    
    // --- Monitor (Theo dõi ??u ra) ---
    initial begin
        $dumpfile("ex2_tb.vcd");
        $dumpvars(0, ex2_tb);
        
        // In ra console m?i khi SW ho?c các LED 7 ?o?n thay ??i
        // (15 = BLANK)
        $monitor("Time=%t | SW=%b | LEDs: [D:%2d] [C:%2d] [B:%2d] [A:%2d]",
                 $time, SW, SEG_D, SEG_C, SEG_B, SEG_A);
    end

endmodule