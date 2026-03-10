//
// === Traffic Light Controller - Single File Version ===
//

// ============================================
// Clock Divider: Generates 1Hz tick from 100MHz
// ============================================
module clock_divider(
    input wire clk,
    input wire reset,
    output reg tick
);

    localparam COUNTER_MAX = 27'd100_000_000 - 1;
    reg [26:0] count;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            count <= 0;
            tick <= 0;
        end else begin
            tick <= (count == COUNTER_MAX);
            count <= (count == COUNTER_MAX) ? 0 : count + 1;
        end
    end
endmodule

// ============================================
// Traffic Light FSM: Controls light sequences
// ============================================
module traffic_fsm(
    input wire clk,
    input wire reset,
    input wire tick,
    input wire set_mode,
    input wire inc_A, dec_A,
    input wire inc_B, dec_B,
    output reg [2:0] A_light, B_light,
    output reg [3:0] counter_A, counter_B,
    output reg [3:0] green_time_A, green_time_B
);

    // Light encoding
    localparam [2:0] RED = 3'b100, YELLOW = 3'b110, GREEN = 3'b010;
    
    // FSM states
    typedef enum reg [1:0] {
        A_GREEN  = 2'b00,
        A_YELLOW = 2'b01,
        B_GREEN  = 2'b10,
        B_YELLOW = 2'b11
    } state_t;
    
    state_t current_state;
    localparam YELLOW_DURATION = 4'd2;

    // Button edge detection
    reg [3:0] btn_prev;
    wire inc_A_edge = inc_A & ~btn_prev[0];
    wire dec_A_edge = dec_A & ~btn_prev[1];
    wire inc_B_edge = inc_B & ~btn_prev[2];
    wire dec_B_edge = dec_B & ~btn_prev[3];

    // Temporary green time storage for set mode
    reg [3:0] temp_green_A, temp_green_B;

    // Main control logic
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            current_state <= A_GREEN;
            {green_time_A, temp_green_A} <= {4'd3, 4'd3};
            {green_time_B, temp_green_B} <= {4'd3, 4'd3};
            {counter_A, counter_B} <= {4'd3, 4'd5};
            btn_prev <= 4'b0;
        end else begin
            // Update button states
            btn_prev <= {inc_B, dec_B, inc_A, dec_A};
            
            if (set_mode) begin
                // Setting mode - adjust green times
                if (inc_A_edge && temp_green_A < 15) temp_green_A <= temp_green_A + 1;
                if (dec_A_edge && temp_green_A > 1)  temp_green_A <= temp_green_A - 1;
                if (inc_B_edge && temp_green_B < 15) temp_green_B <= temp_green_B + 1;
                if (dec_B_edge && temp_green_B > 1)  temp_green_B <= temp_green_B - 1;
                
                counter_A <= temp_green_A;
                counter_B <= temp_green_B;
            end else begin
                // Normal operation mode
                // Apply new settings if changed
                if (green_time_A != temp_green_A || green_time_B != temp_green_B) begin
                    green_time_A <= temp_green_A;
                    green_time_B <= temp_green_B;
                    current_state <= A_GREEN;
                    counter_A <= temp_green_A;
                    counter_B <= temp_green_A + YELLOW_DURATION;
                end

                // Count down on tick
                if (tick) begin
                    if (counter_A != 0) counter_A <= counter_A - 1;
                    if (counter_B != 0) counter_B <= counter_B - 1;

                    // State transitions
                    if (counter_A == 1 || counter_B == 1) begin
                        case (current_state)
                            A_GREEN: begin
                                current_state <= A_YELLOW;
                                counter_A <= YELLOW_DURATION;
                            end
                            A_YELLOW: begin
                                current_state <= B_GREEN;
                                counter_A <= green_time_B + YELLOW_DURATION;
                                counter_B <= green_time_B;
                            end
                            B_GREEN: begin
                                current_state <= B_YELLOW;
                                counter_B <= YELLOW_DURATION;
                            end
                            B_YELLOW: begin
                                current_state <= A_GREEN;
                                counter_B <= green_time_A + YELLOW_DURATION;
                                counter_A <= green_time_A;
                            end
                        endcase
                    end
                end
            end
        end
    end

    // Output logic
    always @(*) begin
        case (current_state)
            A_GREEN:  {A_light, B_light} = {GREEN, RED};
            A_YELLOW: {A_light, B_light} = {YELLOW, RED};
            B_GREEN:  {A_light, B_light} = {RED, GREEN};
            B_YELLOW: {A_light, B_light} = {RED, YELLOW};
            default:  {A_light, B_light} = {RED, RED};
        endcase
    end
endmodule

// ============================================
// Top Module: Connects all components
// ============================================
module traffic_top(
    input wire CLK100MHZ,
    input wire [3:0] BTN,
    input wire [1:0] SW,
    output wire [2:0] A_RGB, B_RGB,
    output wire [3:0] SEG_A, SEG_B
);

    // Internal signals
    wire tick_1hz;
    wire [2:0] light_A, light_B;
    wire [3:0] count_A, count_B;
    wire [3:0] green_A, green_B;

    // Clock divider instance
    clock_divider clk_div (
        .clk(CLK100MHZ),
        .reset(SW[1]),
        .tick(tick_1hz)
    );

    // FSM instance
    traffic_fsm fsm (
        .clk(CLK100MHZ),
        .reset(SW[1]),
        .tick(tick_1hz),
        .set_mode(SW[0]),
        .inc_A(BTN[0]), .dec_A(BTN[1]),
        .inc_B(BTN[2]), .dec_B(BTN[3]),
        .A_light(light_A), .B_light(light_B),
        .counter_A(count_A), .counter_B(count_B),
        .green_time_A(green_A), .green_time_B(green_B)
    );

    // Output assignments
    assign {A_RGB, B_RGB} = {light_A, light_B};
    assign {SEG_A, SEG_B} = {count_A, count_B};

endmodule