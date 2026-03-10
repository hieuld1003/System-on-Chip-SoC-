`timescale 1ns / 1ps

module divu_1iter (
    input  wire [31:0] i_dividend,
    input  wire [31:0] i_divisor,
    input  wire [31:0] i_remainder,
    input  wire [31:0] i_quotient,
    
    output wire [31:0] o_dividend,
    output wire [31:0] o_divisor,
    output wire [31:0] o_remainder,
    output wire [31:0] o_quotient
);

    // 1. Shift Remainder left by 1, and shift in the MSB of Dividend
    wire [31:0] rem_shifted;
    assign rem_shifted = (i_remainder << 1) | ((i_dividend >> 31) & 32'd1);

    // 2. Calculate Remainder
    // Logic from friend's code: check if we can subtract immediately
    assign o_remainder = (rem_shifted >= i_divisor) ? (rem_shifted - i_divisor) : rem_shifted;

    // 3. Calculate Quotient
    // Logic from friend's code: shift left, and if we subtracted, set LSB to 1
    assign o_quotient  = (rem_shifted >= i_divisor) ? ((i_quotient << 1) | 32'd1) : (i_quotient << 1);

    // 4. Prepare Dividend for next stage (shift left to expose next MSB)
    assign o_dividend  = i_dividend << 1;
    
    // 5. Pass Divisor through unchanged
    assign o_divisor   = i_divisor;

endmodule
