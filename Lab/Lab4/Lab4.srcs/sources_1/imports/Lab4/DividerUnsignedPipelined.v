`timescale 1ns / 1ns

module DividerUnsignedPipelined (
    input             clk, 
    input             rst, 
    input      [31:0] i_dividend,
    input      [31:0] i_divisor,
    output reg [31:0] o_remainder,
    output reg [31:0] o_quotient
);
    wire [31:0] div_chain [32:0];
    wire [31:0] rem_chain [32:0];
    wire [31:0] quo_chain [32:0];
    wire [31:0] dvr_chain [32:0];

    // Pipeline Registers for 8 stages
    reg [31:0] stage_dividend  [6:0];
    reg [31:0] stage_remainder [6:0];
    reg [31:0] stage_quotient  [6:0];
    reg [31:0] stage_divisor   [6:0];

    assign div_chain[0] = i_dividend;
    assign dvr_chain[0] = i_divisor;
    assign rem_chain[0] = 32'd0;
    assign quo_chain[0] = 32'd0;

    genvar i, j;
    generate
        for (i = 0; i < 8; i = i + 1) begin : stage_gen
            for (j = 0; j < 4; j = j + 1) begin : iter_gen
                localparam idx = i * 4 + j;
                wire [31:0] in_div;
                wire [31:0] in_rem;
                wire [31:0] in_quo;
                wire [31:0] in_dvr;

                // Mux Logic: Select input from previous pipeline register or previous wire
                if (j == 0 && i > 0) begin : mux_from_reg
                    assign in_div = stage_dividend[i-1];
                    assign in_rem = stage_remainder[i-1];
                    assign in_quo = stage_quotient[i-1];
                    assign in_dvr = stage_divisor[i-1];
                end else begin : mux_from_wire
                    assign in_div = div_chain[idx];
                    assign in_rem = rem_chain[idx];
                    assign in_quo = quo_chain[idx];
                    assign in_dvr = dvr_chain[idx];
                end

                // CHANGED: Instantiating your separate 'divu_1iter' module
                divu_1iter u_iter (
                    .i_dividend (in_div),
                    .i_divisor  (in_dvr),
                    .i_remainder(in_rem),
                    .i_quotient (in_quo),
                    .o_dividend (div_chain[idx+1]),
                    .o_divisor  (dvr_chain[idx+1]),
                    .o_remainder(rem_chain[idx+1]),
                    .o_quotient (quo_chain[idx+1])
                );
            end

            // Pipeline Registers Logic
            if (i < 7) begin : gen_pipeline_regs
                always @(posedge clk) begin
                    if (rst) begin
                        stage_dividend[i]  <= 0;
                        stage_remainder[i] <= 0;
                        stage_quotient[i]  <= 0;
                        stage_divisor[i]   <= 0;
                    end else begin
                        stage_dividend[i]  <= div_chain[(i+1)*4];
                        stage_remainder[i] <= rem_chain[(i+1)*4];
                        stage_quotient[i]  <= quo_chain[(i+1)*4];
                        stage_divisor[i]   <= dvr_chain[(i+1)*4];
                    end
                end
            end
        end
    endgenerate

    // Final Output Register
    always @(posedge clk) begin
        if (rst) begin
            o_remainder <= 0;
            o_quotient  <= 0;
        end else begin
            o_remainder <= rem_chain[32];
            o_quotient  <= quo_chain[32];
        end
    end

endmodule
