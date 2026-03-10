`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/18/2025 08:30:10 AM
// Design Name: 
// Module Name: system
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module system (
    input  [3:0] btn, // 4 nút nh?n (B0, B1, B2, B3)
    output [5:0] led  // 6 ?èn LED (LD0, LD1, LD2, LD3, LD4, LD5)
);

    // Dây ?? l?u tr? 2 s? 32-bit cho phép c?ng
    wire [31:0] A;
    wire [31:0] B;
    
    // Dây ?? nh?n k?t qu? Sum 32-bit
    wire [31:0] Sum;
    wire C_out; // Không dùng trong demo này, nh?ng v?n c?n khai báo

    // --- Logic c?a Demo ---
    
    // 1. Gán ??u vào A = 4 bit t? nút nh?n (zero-extended)
    //    Khi nút ???c nh?n, nó là '1' [cite: 236]
    assign A = {28'b0, btn[3:0]};
    
    // 2. Gán ??u vào B = h?ng s? 26 
    assign B = 32'd26;

    // 3. Kh?i t?o (instantiate) module cla 32-bit c?a b?n
    cla u_cla_32bit (
        .A(A),
        .B(B),
        .C_in(1'b0), // Carry-in ban ??u = 0
        .Sum(Sum),
        .C_out(C_out)
    );

    // 4. Hi?n th? 6 bit th?p c?a k?t qu? Sum ra 6 ?èn LED 
    assign led = Sum[5:0];

endmodule
