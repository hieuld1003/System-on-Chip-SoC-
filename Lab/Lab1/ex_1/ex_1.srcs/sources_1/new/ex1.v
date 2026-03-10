//
// === Traffic Light System - Unified Implementation ===
//

// ============================================
// Module: clock_divider
// ============================================
module clock_divider(
    input wire clk, 
    input wire reset, 
    output reg tick 
);

    reg [26:0] count;
//    localparam MAX_COUNT = 27'd99_999_999;
    localparam MAX_COUNT = 27'd99; // enable for tb 

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            count <= 27'd0;
            tick <= 1'b0;
        end else begin
            if (count >= MAX_COUNT) begin
                count <= 27'd0;
                tick <= 1'b1;
            end else begin
                count <= count + 27'd1;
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

// Color definitions
localparam RED    = 3'b100;
localparam YELLOW = 3'b110;
localparam GREEN  = 3'b010;

// State definitions
localparam STATE_A_GREEN  = 2'b00;
localparam STATE_A_YELLOW = 2'b01;
localparam STATE_B_GREEN  = 2'b10;
localparam STATE_B_YELLOW = 2'b11;

reg [1:0] state;
localparam YELLOW_TIME = 4'd2;

// Edge detection registers
reg inc_A_prev, dec_A_prev, inc_B_prev, dec_B_prev;
reg [3:0] green_time_temp_A, green_time_temp_B;

always @(posedge clk or posedge reset) begin
    if (reset) begin
        state <= STATE_A_GREEN;
        green_time_A <= 4'd3;
        green_time_temp_A <= 4'd3;
        green_time_B <= 4'd3;
        green_time_temp_B <= 4'd3;
        
        counter_A <= 4'd3;
        counter_B <= 4'd5;
        
        inc_A_prev <= 1'b0; 
        dec_A_prev <= 1'b0;
        inc_B_prev <= 1'b0; 
        dec_B_prev <= 1'b0;
    end else begin
        // Store previous button states
        inc_A_prev <= inc_A; 
        dec_A_prev <= dec_A;
        inc_B_prev <= inc_B; 
        dec_B_prev <= dec_B;
        
        if (set_mode) begin
            // Adjust green time for A
            if (inc_A && !inc_A_prev && (green_time_temp_A < 4'd15)) 
                green_time_temp_A <= green_time_temp_A + 4'd1;
            if (dec_A && !dec_A_prev && (green_time_temp_A > 4'd1)) 
                green_time_temp_A <= green_time_temp_A - 4'd1;
            
            // Adjust green time for B    
            if (inc_B && !inc_B_prev && (green_time_temp_B < 4'd15)) 
                green_time_temp_B <= green_time_temp_B + 4'd1;
            if (dec_B && !dec_B_prev && (green_time_temp_B > 4'd1)) 
                green_time_temp_B <= green_time_temp_B - 4'd1;

            // Display temp values
            counter_A <= green_time_temp_A;
            counter_B <= green_time_temp_B;

        end else begin
            // Apply new settings if changed
            if (green_time_A != green_time_temp_A || green_time_B != green_time_temp_B) begin
                green_time_A <= green_time_temp_A;
                green_time_B <= green_time_temp_B;
                state <= STATE_A_GREEN;
                counter_A <= green_time_temp_A;
                counter_B <= green_time_temp_A + YELLOW_TIME;
            end

            // Normal operation with tick
            if (tick) begin
                // Decrement counters
                if (counter_A > 4'd0) 
                    counter_A <= counter_A - 4'd1;
                if (counter_B > 4'd0)
                    counter_B <= counter_B - 4'd1;

                // State transitions
                if (counter_A == 4'd1 || counter_B == 4'd1) begin 
                    case (state)
                        STATE_A_GREEN: begin
                            state <= STATE_A_YELLOW;
                            counter_A <= YELLOW_TIME;
                        end
                        STATE_A_YELLOW: begin
                            state <= STATE_B_GREEN;
                            counter_A <= green_time_B + YELLOW_TIME;
                            counter_B <= green_time_B;
                        end
                        STATE_B_GREEN: begin
                            state <= STATE_B_YELLOW;
                            counter_B <= YELLOW_TIME;
                        end
                        STATE_B_YELLOW: begin
                            state <= STATE_A_GREEN;
                            counter_B <= green_time_A + YELLOW_TIME;
                            counter_A <= green_time_A;
                        end
                    endcase
                end
            end
        end
    end
end

// Light output logic
always @(*) begin
    case (state)
        STATE_A_GREEN:  begin A_light = GREEN;  B_light = RED; end
        STATE_A_YELLOW: begin A_light = YELLOW; B_light = RED; end
        STATE_B_GREEN:  begin A_light = RED;    B_light = GREEN; end
        STATE_B_YELLOW: begin A_light = RED;    B_light = YELLOW; end
        default:        begin A_light = RED;    B_light = RED; end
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

// Internal signals
wire tick;
wire reset = SW[1];
wire set_mode = SW[0];

wire inc_A = BTN[0];
wire dec_A = BTN[1];
wire inc_B = BTN[2];
wire dec_B = BTN[3];

// Instantiate clock divider
clock_divider u_clkdiv(
    .clk(CLK100MHZ), 
    .reset(reset), 
    .tick(tick)
);

wire [2:0] A_light_w, B_light_w;
wire [3:0] counter_A_w, counter_B_w;
wire [3:0] green_time_A_w, green_time_B_w;

// Instantiate FSM controller
traffic_fsm u_fsm(
    .clk(CLK100MHZ), 
    .reset(reset), 
    .tick(tick), 
    .set_mode(set_mode),
    .inc_A(inc_A), 
    .dec_A(dec_A),
    .inc_B(inc_B), 
    .dec_B(dec_B),
    .A_light(A_light_w), 
    .B_light(B_light_w), 
    .counter_A(counter_A_w),
    .counter_B(counter_B_w),
    .green_time_A(green_time_A_w),
    .green_time_B(green_time_B_w)
);

// Output assignments
assign A_RGB = A_light_w;
assign B_RGB = B_light_w;
assign SEG_A = counter_A_w;
assign SEG_B = counter_B_w;

endmodule