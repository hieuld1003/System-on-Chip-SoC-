`timescale 1ns / 1ps

module divider_unsigned_tb;

    // 1. Khai báo các tín hi?u ?? n?i vào DUT (Device Under Test)
    // Input c?a DUT thì khai báo là reg (?? gán giá tr? trong block initial)
    reg [31:0] tb_dividend;
    reg [31:0] tb_divisor;
    
    // Output c?a DUT thì khai báo là wire (?? quan sát)
    wire [31:0] tb_remainder;
    wire [31:0] tb_quotient;

    // 2. G?i module c?n test (Instantiate the DUT)
    divider_unsigned dut (
        .i_dividend(tb_dividend),
        .i_divisor(tb_divisor),
        .o_remainder(tb_remainder),
        .o_quotient(tb_quotient)
    );

    // 3. Kh?i kh?i t?o stimulus (t?o tín hi?u ki?m tra)
    initial begin
        $display("--------------------------------------------------");
        $display("Starting Simulation for Unsigned Divider");
        $display("--------------------------------------------------");

        // --- Test Case 1: Phép chia thông th??ng (100 / 10) ---
        tb_dividend = 32'd100;
        tb_divisor  = 32'd10;
        #20; // ??i 20ns cho m?ch t? h?p tính toán xong
        $display("Case 1: 100 / 10 | Quot: %d (Exp: 10), Rem: %d (Exp: 0)", tb_quotient, tb_remainder);
        
        // Check t? ??ng
        if (tb_quotient !== 10 || tb_remainder !== 0) $display("--> FAILED!");
        else $display("--> PASSED!");

        // --- Test Case 2: Phép chia có d? (100 / 3) ---
        tb_dividend = 32'd100;
        tb_divisor  = 32'd3;
        #20;
        $display("Case 2: 100 / 3  | Quot: %d (Exp: 33), Rem: %d (Exp: 1)", tb_quotient, tb_remainder);
        if (tb_quotient !== 33 || tb_remainder !== 1) $display("--> FAILED!"); else $display("--> PASSED!");

        // --- Test Case 3: Chia s? l?n (Full 32-bit range test nh?) ---
        tb_dividend = 32'hFFFF_FFF0; // S? r?t l?n
        tb_divisor  = 32'd16;
        #20;
        $display("Case 3: Large / 16 | Quot: %h, Rem: %d", tb_quotient, tb_remainder);

        // --- Test Case 4: Tr??ng h?p chia cho l?n h?n s? b? chia (10 / 20) ---
        tb_dividend = 32'd10;
        tb_divisor  = 32'd20;
        #20;
        $display("Case 4: 10 / 20  | Quot: %d (Exp: 0), Rem: %d (Exp: 10)", tb_quotient, tb_remainder);
        if (tb_quotient !== 0 || tb_remainder !== 10) $display("--> FAILED!"); else $display("--> PASSED!");

        // --- Test Case 5: Chia cho 0 (Edge Case) ---
        // L?u ý: M?ch này không có logic b?t l?i chia cho 0, nên k?t qu? s? ra max value ho?c rác tùy logic
        tb_dividend = 32'd50;
        tb_divisor  = 32'd0;
        #20;
        $display("Case 5: 50 / 0   | Quot: %d (Undefined behavior hardware)", tb_quotient);

        $display("--------------------------------------------------");
        $display("Simulation Finished");
        $finish; // D?ng mô ph?ng
    end

endmodule