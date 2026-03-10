`timescale 1ns / 1ps

module ex1_tb;

    // Tham s?
    localparam CLK_PERIOD = 10;     // 100MHz Clock (10ns period)
    
    // ??NH NGH?A TH?I GIAN MÔ PH?NG M?I
    // 1 tick = 100 chu k? * 10ns = 1000ns (ph?i kh?p v?i MAX_COUNT = 99 trong clock_divider)
    localparam TICK_TIME = 1000; 

    // Tín hi?u k?t n?i ??n DUT
    reg  CLK100MHZ;
    reg  [3:0] BTN;
    reg  [1:0] SW;
    wire [2:0] A_RGB;
    wire [2:0] B_RGB;
    wire [3:0] SEG_A;
    wire [3:0] SEG_B;

    // Instantiate (kh?i t?o) module 'traffic_top'
    traffic_top uut (
        .CLK100MHZ(CLK100MHZ),
        .BTN(BTN),
        .SW(SW),
        .A_RGB(A_RGB),
        .B_RGB(B_RGB),
        .SEG_A(SEG_A),
        .SEG_B(SEG_B)
    );

    // 1. T?o Clock
    initial begin
        CLK100MHZ = 0;
        forever #(CLK_PERIOD / 2) CLK100MHZ = ~CLK100MHZ;
    end

    // 2. K?ch b?n Test (?ã ???c rút ng?n)
    initial begin
        $dumpfile("traffic_tb.vcd");
        $dumpvars(0, ex1_tb);

        // -- Giai ?o?n 1: Kh?i t?o và Reset --
        $display("T=%0t: B?t ??u Testbench. (1 tick = %0d ns)", $time, TICK_TIME);
        BTN <= 4'b0000;
        SW  <= 2'b00;  // reset = 0, set_mode = 0

        SW[1] <= 1'b1; // Áp d?ng reset
        #(CLK_PERIOD * 10); // Gi? reset trong 100ns
        $display("T=%0t: ?ã reset h? th?ng.", $time);
        
        SW[1] <= 1'b0; // Nh? reset
        $display("T=%0t: Nh? reset. Ch?y ? ch? ?? bình th??ng (Normal Mode).", $time);
        
        // -- Giai ?o?n 2: Ch?y Normal Mode v?i giá tr? m?c ??nh --
        // Chu k? = 3(A_GRN) + 2(A_YEL) + 3(B_GRN) + 2(B_YEL) = 10 ticks
        // Ch? 11 ticks ?? xem 1 chu k? ??y ??
        #(11 * TICK_TIME); 
        $display("T=%0t: Hoàn thành 1 chu k? m?c ??nh (10 ticks).", $time);

        // -- Giai ?o?n 3: Vào Set Mode và thay ??i th?i gian --
        SW[0] <= 1'b1; // B?t Set Mode
        #(1 * TICK_TIME); // Ch? 1 tick
        $display("T=%0t: ?ã vào Set Mode (SW[0]=1).", $time);
        
        // T?ng green_time_A t? 3 -> 5 (nh?n BTN[0] 2 l?n)
        $display("T=%0t: T?ng green_time_A lên 5.", $time);
        BTN[0] <= 1'b1; #(CLK_PERIOD * 5); BTN[0] <= 1'b0; #(CLK_PERIOD * 5);
        BTN[0] <= 1'b1; #(CLK_PERIOD * 5); BTN[0] <= 1'b0;
        #(1 * TICK_TIME); // Ch? 1 tick

        // Gi?m green_time_B t? 3 -> 2 (nh?n BTN[3] 1 l?n)
        $display("T=%0t: Gi?m green_time_B xu?ng 2.", $time);
        BTN[3] <= 1'b1; #(CLK_PERIOD * 5); BTN[3] <= 1'b0;
        #(1 * TICK_TIME); // Ch? 1 tick

        // -- Giai ?o?n 4: Thoát Set Mode và ch?y v?i giá tr? m?i --
        SW[0] <= 1'b0; // T?t Set Mode
        $display("T=%0t: Thoát Set Mode. FSM reset v? A_GREEN.", $time);
        
        // Chu k? m?i = 5(A_GRN) + 2(A_YEL) + 2(B_GRN) + 2(B_YEL) = 11 ticks
        // Ch? 12 ticks ?? xem chu k? m?i
        #(12 * TICK_TIME);

        // -- Giai ?o?n 5: K?t thúc --
        $display("T=%0t: Testbench hoàn t?t.", $time);
        $finish; // K?t thúc mô ph?ng
    end

endmodule