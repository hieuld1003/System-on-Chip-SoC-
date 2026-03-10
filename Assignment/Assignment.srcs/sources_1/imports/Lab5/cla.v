`timescale 1ns / 1ps

module gp1(input wire a, b, output wire g, p);
    assign g = a & b;
    assign p = a | b;
endmodule

module gp4(input wire [3:0] gin, pin, input wire cin, output wire gout, pout, output wire [2:0] cout);
    assign pout = &pin;
    assign gout = gin[3] | (pin[3] & gin[2]) | (pin[3] & pin[2] & gin[1]) | (pin[3] & pin[2] & pin[1] & gin[0]);
    assign cout[0] = gin[0] | (pin[0] & cin);
    assign cout[1] = gin[1] | (pin[1] & gin[0]) | (pin[1] & pin[0] & cin);
    assign cout[2] = gin[2] | (pin[2] & gin[1]) | (pin[2] & pin[1] & gin[0]) | (pin[2] & pin[1] & pin[0] & cin);
endmodule

module gp8(input wire [7:0] gin, pin, input wire cin, output wire gout, pout, output wire [6:0] cout);
    assign pout = &pin;
    assign gout = gin[7] | (pin[7] & gin[6]) | (pin[7] & pin[6] & gin[5]) | (pin[7] & pin[6] & pin[5] & gin[4]) |
                  (pin[7] & pin[6] & pin[5] & pin[4] & gin[3]) | (pin[7] & pin[6] & pin[5] & pin[4] & pin[3] & gin[2]) |
                  (pin[7] & pin[6] & pin[5] & pin[4] & pin[3] & pin[2] & gin[1]) | 
                  (pin[7] & pin[6] & pin[5] & pin[4] & pin[3] & pin[2] & pin[1] & gin[0]);

    assign cout[0] = gin[0] | (pin[0] & cin);
    assign cout[1] = gin[1] | (pin[1] & gin[0]) | (pin[1] & pin[0] & cin);
    assign cout[2] = gin[2] | (pin[2] & gin[1]) | (pin[2] & pin[1] & gin[0]) | (pin[2] & pin[1] & pin[0] & cin);
    assign cout[3] = gin[3] | (pin[3] & gin[2]) | (pin[3] & pin[2] & gin[1]) | (pin[3] & pin[2] & pin[1] & gin[0]) | (pin[3] & pin[2] & pin[1] & pin[0] & cin);
    assign cout[4] = gin[4] | (pin[4] & gin[3]) | (pin[4] & pin[3] & gin[2]) | (pin[4] & pin[3] & gin[2] & gin[1]) | (pin[4] & pin[3] & pin[2] & pin[1] & gin[0]) | (pin[4] & pin[3] & pin[2] & pin[1] & pin[0] & cin);
    assign cout[5] = gin[5] | (pin[5] & gin[4]) | (pin[5] & pin[4] & gin[3]) | (pin[5] & pin[4] & pin[3] & gin[2]) | (pin[5] & pin[4] & pin[3] & pin[2] & gin[1]) | (pin[5] & pin[4] & pin[3] & pin[2] & pin[1] & gin[0]) | (pin[5] & pin[4] & pin[3] & pin[2] & pin[1] & pin[0] & cin);
    assign cout[6] = gin[6] | (pin[6] & gin[5]) | (pin[6] & pin[5] & gin[4]) | (pin[6] & pin[5] & pin[4] & gin[3]) | (pin[6] & pin[5] & pin[4] & pin[3] & gin[2]) | (pin[6] & pin[5] & pin[4] & pin[3] & pin[2] & gin[1]) | (pin[6] & pin[5] & pin[4] & pin[3] & pin[2] & pin[1] & gin[0]) | (pin[6] & pin[5] & pin[4] & pin[3] & pin[2] & pin[1] & pin[0] & cin);
endmodule

module cla (input wire [31:0] a, b, input wire cin, output wire [31:0] sum);
    wire [31:0] g, p;
    wire [7:0] g_from_gp4, p_from_gp4;
    wire [6:0] block_carries;
    wire [2:0] internal_carries [7:0];
    wire [31:0] c;
    wire [31:0] p_xor = a ^ b;

    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin : gen_gp1
            gp1 u_gp1 (.a(a[i]), .b(b[i]), .g(g[i]), .p(p[i]));
        end

        for (i = 0; i < 8; i = i + 1) begin : gen_gp4
            localparam base = i * 4;
            gp4 u_gp4 (
                .gin(g[base + 3 : base]),
                .pin(p[base + 3 : base]),
                .cin((i == 0) ? cin : block_carries[i-1]),
                .gout(g_from_gp4[i]),
                .pout(p_from_gp4[i]),
                .cout(internal_carries[i])
            );
        end

        assign c[0] = cin;
        for (i = 0; i < 8; i = i + 1) begin : gen_stitch_carries
            localparam base = i * 4;
            assign c[base+1] = internal_carries[i][0];
            assign c[base+2] = internal_carries[i][1];
            assign c[base+3] = internal_carries[i][2];
            // FIX: Added named block 'gen_connect_block' to satisfy Verilator
            if (i < 7) begin : gen_connect_block 
                assign c[base+4] = block_carries[i];
            end
        end
    endgenerate

    // FIX: Added lint_off/on to ignore empty connection warnings
    /* verilator lint_off PINCONNECTEMPTY */
    gp8 u_gp8 (
        .gin(g_from_gp4), .pin(p_from_gp4), .cin(cin),
        .gout(), .pout(), .cout(block_carries)
    );
    /* verilator lint_on PINCONNECTEMPTY */

    assign sum = p_xor ^ c;
endmodule
