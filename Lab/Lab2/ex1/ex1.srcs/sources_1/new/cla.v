`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/18/2025 08:21:10 AM
// Design Name: 
// Module Name: cla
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


module gp1 (
    input  A,
    input  B,
    output g,
    output p
);
    assign g = A & B;
    assign p = A | B;
endmodule


module gp4 (
    input  [3:0] g_in,
    input  [3:0] p_in,
    input  c_in,       
    
    output g_out,     
    output p_out,     
    output [2:0] c_out
);

    assign g_out = g_in[3] | 
                   (p_in[3] & g_in[2]) | 
                   (p_in[3] & p_in[2] & g_in[1]) | 
                   (p_in[3] & p_in[2] & p_in[1] & g_in[0]);

    assign p_out = &p_in;

    assign c_out[0] = g_in[0] | (p_in[0] & c_in);
    
    assign c_out[1] = g_in[1] | 
                      (p_in[1] & g_in[0]) | 
                      (p_in[1] & p_in[0] & c_in);
                      
    assign c_out[2] = g_in[2] | 
                      (p_in[2] & g_in[1]) | 
                      (p_in[2] & p_in[1] & g_in[0]) | 
                      (p_in[2] & p_in[1] & p_in[0] & c_in);

endmodule


module gp8 (
    input  [7:0] g_in,
    input  [7:0] p_in,
    input  c_in,       
    
    output [7:0] c_out
);

    assign c_out[0] = g_in[0] | (p_in[0] & c_in);

    assign c_out[1] = g_in[1] | 
                      (p_in[1] & g_in[0]) | 
                      (p_in[1] & p_in[0] & c_in);

    assign c_out[2] = g_in[2] | 
                      (p_in[2] & g_in[1]) | 
                      (p_in[2] & p_in[1] & g_in[0]) | 
                      (p_in[2] & p_in[1] & p_in[0] & c_in);

    assign c_out[3] = g_in[3] | 
                      (p_in[3] & g_in[2]) | 
                      (p_in[3] & p_in[2] & g_in[1]) | 
                      (p_in[3] & p_in[2] & p_in[1] & g_in[0]) | 
                      (p_in[3] & p_in[2] & p_in[1] & p_in[0] & c_in);

    assign c_out[4] = g_in[4] | 
                      (p_in[4] & g_in[3]) | 
                      (p_in[4] & p_in[3] & g_in[2]) | 
                      (p_in[4] & p_in[3] & p_in[2] & g_in[1]) | 
                      (p_in[4] & p_in[3] & p_in[2] & p_in[1] & g_in[0]) | 
                      (p_in[4] & p_in[3] & p_in[2] & p_in[1] & p_in[0] & c_in);

    assign c_out[5] = g_in[5] | 
                      (p_in[5] & g_in[4]) | 
                      (p_in[5] & p_in[4] & g_in[3]) | 
                      (p_in[5] & p_in[4] & g_in[3] & g_in[2]) | 
                      (p_in[5] & p_in[4] & p_in[3] & p_in[2] & g_in[1]) | 
                      (p_in[5] & p_in[4] & p_in[3] & p_in[2] & p_in[1] & g_in[0]) | 
                      (p_in[5] & p_in[4] & p_in[3] & p_in[2] & p_in[1] & p_in[0] & c_in);

    assign c_out[6] = g_in[6] | 
                      (p_in[6] & g_in[5]) | 
                      (p_in[6] & p_in[5] & g_in[4]) | 
                      (p_in[6] & p_in[5] & p_in[4] & g_in[3]) | 
                      (p_in[6] & p_in[5] & p_in[4] & g_in[3] & g_in[2]) | 
                      (p_in[6] & p_in[5] & p_in[4] & g_in[3] & p_in[2] & g_in[1]) | 
                      (p_in[6] & p_in[5] & p_in[4] & g_in[3] & p_in[2] & p_in[1] & g_in[0]) | 
                      (p_in[6] & p_in[5] & p_in[4] & g_in[3] & p_in[2] & p_in[1] & p_in[0] & c_in);

    assign c_out[7] = g_in[7] | 
                      (p_in[7] & g_in[6]) | 
                      (p_in[7] & p_in[6] & g_in[5]) | 
                      (p_in[7] & p_in[6] & p_in[5] & g_in[4]) | 
                      (p_in[7] & p_in[6] & p_in[5] & p_in[4] & g_in[3]) | 
                      (p_in[7] & p_in[6] & p_in[5] & p_in[4] & p_in[3] & g_in[2]) | 
                      (p_in[7] & p_in[6] & p_in[5] & p_in[4] & p_in[3] & p_in[2] & g_in[1]) | 
                      (p_in[7] & p_in[6] & p_in[5] & p_in[4] & p_in[3] & p_in[2] & p_in[1] & g_in[0]) | 
                      (p_in[7] & p_in[6] & p_in[5] & p_in[4] & p_in[3] & p_in[2] & p_in[1] & p_in[0] & c_in);

endmodule


module cla (
    input  [31:0] A,
    input  [31:0] B,
    input  C_in,
    output [31:0] Sum,
    output C_out
);

    wire [31:0] g_bit;
    wire [31:0] p_bit;
    
    wire [31:0] p_sum = A ^ B;

    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin : gen_gp1_modules
            gp1 u_gp1 (
                .A(A[i]),
                .B(B[i]),
                .g(g_bit[i]),
                .p(p_bit[i])
            );
        end
    endgenerate

    
    wire [7:0] g_group;
    wire [7:0] p_group;
    
    wire [7:0] c_inter_group;
    
    wire [23:0] c_intra_group;

    generate
        for (i = 0; i < 8; i = i + 1) begin : gen_gp4_modules
            gp4 u_gp4 (
                .g_in(g_bit[4*i + 3 : 4*i]),
                .p_in(p_bit[4*i + 3 : 4*i]),
                .c_in(c_inter_group[i]),
                
                .g_out(g_group[i]),
                .p_out(p_group[i]),
                .c_out(c_intra_group[3*i + 2 : 3*i])
            );
        end
    endgenerate

    
    wire [7:0] c_from_gp8;
    
    gp8 u_gp8 (
        .g_in(g_group),
        .p_in(p_group),
        .c_in(C_in),
        .c_out(c_from_gp8)
    );

    assign c_inter_group[0] = C_in;
    assign c_inter_group[7:1] = c_from_gp8[6:0];
    
    assign C_out = c_from_gp8[7];


    wire [31:0] all_carries_in;

    generate
        for (i = 0; i < 8; i = i + 1) begin : gen_carry_assembly
            assign all_carries_in[4*i] = c_inter_group[i];
            
            assign all_carries_in[4*i + 1] = c_intra_group[3*i];
            assign all_carries_in[4*i + 2] = c_intra_group[3*i + 1];
            assign all_carries_in[4*i + 3] = c_intra_group[3*i + 2];
        end
    endgenerate

    assign Sum = p_sum ^ all_carries_in;

endmodule
