//
// === Combined Traffic Light Controller ===
//

// ============================================
// Module: clock_divider
// ============================================
module clock_divider(
    input wire clk, // 100 MHz
    input wire reset, // active high
    output reg tick // 1-cycle pulse at 1 Hz
);

    reg [26:0] count;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            count <= 27'd0;
            tick <= 1'b0;
        end else begin
            if (count == 27'd100_000_000 - 1) begin
                count <= 27'd0;
                tick <= 1'b1;
            end else begin
                count <= count + 1;
                tick <= 1'b0;
            end
        end
    end
endmodule

// ============================================
// Module: traffic_fsm
// ============================================
module traffic_fsm(
    input wire clk,
    input wire reset,
    input wire tick,
    input wire set_mode,
    input wire inc_A,
    input wire dec_A,
    input wire inc_B,
    input wire dec_B,
    output reg [2:0] A_light,
    output reg [2:0] B_light,
    output reg [3:0] counter_A,
    output reg [3:0] counter_B,
    output reg [3:0] green_time_A,
    output reg [3:0] green_time_B
);

// --- Fixed Colors (to match XDC) ---
localparam RED    = 3'b100;
localparam YELLOW = 3'b110;
localparam GREEN  = 3'b010;
// ------------------------------------

localparam S0 = 2'b00, S1 = 2'b01, S2 = 2'b10, S3 = 2'b11;
reg [1:0] state;

localparam Y_TIME = 4'd2;

// Registers for set mode
reg inc_A_prev, dec_A_prev, inc_B_prev, dec_B_prev;
reg [3:0] green_time_temp_A, green_time_temp_B;

always @(posedge clk or posedge reset) begin
    if (reset) begin
        state <= S0;
        green_time_A <= 4'd3;
        green_time_temp_A <= 4'd3;
        green_time_B <= 4'd3;
        green_time_temp_B <= 4'd3;
        
        counter_A <= 4'd3;
        counter_B <= 4'd5;
        
        inc_A_prev <= 1'b0; dec_A_prev <= 1'b0;
        inc_B_prev <= 1'b0; dec_B_prev <= 1'b0;
    end else begin
        inc_A_prev <= inc_A; dec_A_prev <= dec_A;
        inc_B_prev <= inc_B; dec_B_prev <= dec_B;
        
        if (set_mode) begin
            if (inc_A && !inc_A_prev && (green_time_temp_A < 4'd15)) 
                green_time_temp_A <= green_time_temp_A + 1;
            if (dec_A && !dec_A_prev && (green_time_temp_A > 4'd1)) 
                green_time_temp_A <= green_time_temp_A - 1;
                
            if (inc_B && !inc_B_prev && (green_time_temp_B < 4'd15)) 
                green_time_temp_B <= green_time_temp_B + 1;
            if (dec_B && !dec_B_prev && (green_time_temp_B > 4'd1)) 
                green_time_temp_B <= green_time_temp_B - 1;

            counter_A <= green_time_temp_A;
            counter_B <= green_time_temp_B;

        end else begin
            if (green_time_A != green_time_temp_A || green_time_B != green_time_temp_B) begin
                 green_time_A <= green_time_temp_A;
                 green_time_B <= green_time_temp_B;
                 state <= S0;
                 counter_A <= green_time_temp_A;
                 counter_B <= green_time_temp_A + Y_TIME;
            end

            if (tick) begin
                if (counter_A > 4'd0) 
                    counter_A <= counter_A - 1;
                if (counter_B > 4'd0)
                    counter_B <= counter_B - 1;

                if (counter_A == 4'd1 || counter_B == 4'd1) begin 
                    case (state)
                        S0: begin
                                state <= S1;
                                counter_A <= Y_TIME;
                           end
                        S1: begin
                                state <= S2;
                                counter_A <= green_time_B + Y_TIME;
                                counter_B <= green_time_B;
                           end
                        S2: begin
                                state <= S3;
                                counter_B <= Y_TIME;
                           end
                        S3: begin
                                state <= S0;
                                counter_B <= green_time_A + Y_TIME;
                                counter_A <= green_time_A;
                           end
                    endcase
                end
            end
        end
    end
end

always @(*) begin
    case (state)
        S0: begin A_light = GREEN;  B_light = RED; end
        S1: begin A_light = YELLOW; B_light = RED; end
        S2: begin A_light = RED;    B_light = GREEN; end
        S3: begin A_light = RED;    B_light = YELLOW; end
        default: begin A_light = RED; B_light = RED; end
    endcase
end
endmodule

// ============================================
// Module: traffic_top (Top Level)
// ============================================
module traffic_top(
    input wire CLK100MHZ,
    input wire [3:0] BTN,
    input wire [1:0] SW,
    output wire [2:0] A_RGB,
    output wire [2:0] B_RGB,
    output wire [3:0] SEG_A,
    output wire [3:0] SEG_B
);

wire tick;
wire reset = SW[1];
wire set_mode = SW[0];

wire inc_A = BTN[0];
wire dec_A = BTN[1];
wire inc_B = BTN[2];
wire dec_B = BTN[3];

clock_divider u_clkdiv(.clk(CLK100MHZ), .reset(reset), .tick(tick));

wire [2:0] A_light_w, B_light_w;
wire [3:0] counter_A_w, counter_B_w;
wire [3:0] green_time_A_w, green_time_B_w;

traffic_fsm u_fsm(
    .clk(CLK100MHZ), 
    .reset(reset), 
    .tick(tick), 
    .set_mode(set_mode),
    .inc_A(inc_A), .dec_A(dec_A),
    .inc_B(inc_B), .dec_B(dec_B),
    .A_light(A_light_w), .B_light(B_light_w), 
    .counter_A(counter_A_w),
    .counter_B(counter_B_w),
    .green_time_A(green_time_A_w),
    .green_time_B(green_time_B_w)
);

assign A_RGB = A_light_w;
assign B_RGB = B_light_w;
assign SEG_A = counter_A_w;
assign SEG_B = counter_B_w;

endmodule