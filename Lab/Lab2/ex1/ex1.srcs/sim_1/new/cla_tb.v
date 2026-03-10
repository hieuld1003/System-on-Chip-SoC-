`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Testbench cho module 32-bit Carry Look-ahead Adder (cla)
//////////////////////////////////////////////////////////////////////////////////

module cla_tb;

    // --- Tín hi?u (reg cho input, wire cho output) ---
    reg  [31:0] A;
    reg  [31:0] B;
    reg         C_in;
    wire [31:0] Sum;
    wire        C_out;

    // --- Kh?i t?o (instantiate) module c?n test (Device Under Test - DUT) ---
    // Tên module "cla" ph?i kh?p v?i module c?a b?n trong file cla.v
    cla uut (
        .A(A),
        .B(B),
        .C_in(C_in),
        .Sum(Sum),
        .C_out(C_out)
    );

    // --- Kh?i monitor ?? in k?t qu? ra console ---
    initial begin
        // In tiêu ?? cho console
        $display("---------------------------------------------------------");
        $display("B?t ??u Testbench cho 32-bit CLA (cla_tb.v)");
        $display("Time | C_in | A (hex)  | B (hex)  | Sum (hex)  | C_out");
        $display("---------------------------------------------------------");
        
        // $monitor s? t? ??ng in ra dòng này m?i khi 1 tín hi?u thay ??i
        $monitor("%4dns |  %b   | %h | %h | %h |   %b", 
                 $time, C_in, A, B, Sum, C_out);
    end

    // --- Kh?i STIMULUS (t?o các test case) ---
    initial begin
        // B?t ??u v?i giá tr? kh?i t?o
        A    = 32'd0;
        B    = 32'd0;
        C_in = 1'b0;
        #50; // Ch? 50ns

        // Test 1: Phép c?ng ??n gi?n (gi?ng trên m?ch)
        $display("\nTest 1: 0 + 26, C_in = 0");
        A    = 32'd0;
        B    = 32'd26;
        C_in = 1'b0;
        #50; // Expected: Sum = 26 (0x1A), C_out = 0

        // Test 2: Phép c?ng ??n gi?n (gi?ng trên m?ch, max input)
        $display("\nTest 2: 15 + 26, C_in = 0");
        A    = 32'd15;
        B    = 32'd26;
        C_in = 1'b0;
        #50; // Expected: Sum = 41 (0x29), C_out = 0

        // Test 3: Phép c?ng ??n gi?n v?i C_in
        $display("\nTest 3: 15 + 26, C_in = 1");
        A    = 32'd15;
        B    = 32'd26;
        C_in = 1'b1;
        #50; // Expected: Sum = 42 (0x2A), C_out = 0

        // Test 4: Test carry-out n?i b? (15 + 1)
        $display("\nTest 4: 15 + 1, C_in = 0 (Test carry trong gp4)");
        A    = 32'd15; // ...00001111
        B    = 32'd1;  // ...00000001
        C_in = 1'b0;
        #50; // Expected: Sum = 16 (0x10), C_out = 0

        // Test 5: Test chu?i Propagate dài nh?t (toàn 1 + 1)
        // ?ây là test quan tr?ng nh?t cho CLA!
        $display("\nTest 5: 0xFFFFFFFF + 1, C_in = 0 (Test Propagate)");
        A    = 32'hFFFFFFFF;
        B    = 32'd1;
        C_in = 1'b0;
        #50; // Expected: Sum = 0x00000000, C_out = 1

        // Test 6: Test chu?i Propagate dài nh?t v?i C_in
        $display("\nTest 6: 0xFFFFFFFF + 0, C_in = 1 (Test Propagate)");
        A    = 32'hFFFFFFFF;
        B    = 32'd0;
        C_in = 1'b1;
        #50; // Expected: Sum = 0x00000000, C_out = 1

        // Test 7: Test Generate ? m?i bit
        $display("\nTest 7: 0xFFFFFFFF + 0xFFFFFFFF, C_in = 0 (Test Generate)");
        A    = 32'hFFFFFFFF;
        B    = 32'hFFFFFFFF;
        C_in = 1'b0;
        #50; // Expected: Sum = 0xFFFFFFFE, C_out = 1
        
        // Test 8: Test 2 s? hex l?n (không C_out)
        $display("\nTest 8: 0xA5A5A5A5 + 0x5A5A5A5A, C_in = 0");
        A    = 32'hA5A5A5A5;
        B    = 32'h5A5A5A5A;
        C_in = 1'b0;
        #50; // Expected: Sum = 0xFFFFFFFF, C_out = 0

        // Test 9: Test 2 s? hex l?n (có C_out)
        $display("\nTest 9: 0xDEADBEEF + 0xCAFEBABE, C_in = 1");
        A    = 32'hDEADBEEF;
        B    = 32'hCAFEBABE;
        C_in = 1'b1;
        #50; // Expected: Sum = 0xA9ACAB0, C_out = 1 (vì 0x1A9ACAAF + 1)

        // Test 10: Test s? âm (s? bù 2)
        $display("\nTest 10: -1 + 1, C_in = 0");
        A    = 32'hFFFFFFFF; // -1 (bù 2)
        B    = 32'd1;         //  1
        C_in = 1'b0;
        #50; // Expected: Sum = 0x00000000, C_out = 1

        // K?t thúc simulation
        $display("\nHoàn thành testbench.");
        #50;
        $finish; // L?nh k?t thúc mô ph?ng
    end

endmodule