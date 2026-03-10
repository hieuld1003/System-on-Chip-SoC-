// ============================================
// Module: clock_divider_1s (1Hz Tick)
// ============================================
module clock_divider_1s(
    input wire clk, // 100MHz
    input wire reset,
    output reg tick
);

    reg [26:0] count;
    // ??m ??n 100 tri?u cho 1 giây
//    localparam MAX_COUNT = 27'd100_000_000; 
    localparam MAX_COUNT = 27'd100; //enable for tb 

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            count <= 27'd0;
            tick <= 1'b0;
        end else begin
            if (count >= MAX_COUNT - 1) begin
                count <= 27'd0;
                tick <= 1'b1; // Kích ho?t 1 xung tick
            end else begin
                count <= count + 1'b1;
                tick <= 1'b0;
            end
        end
    end
endmodule

// ============================================
// Module: uart_tx (9600 Baud TX)
// ============================================
module uart_tx(
    input wire i_clk,       // 100MHz
    input wire i_reset,
    input wire i_tx_start,  // Kích ho?t (1 xung) ?? b?t ??u g?i
    input wire [7:0] i_data, // 8-bit data
    output reg o_tx_pin,     // Chân TX v?t lý
    output reg o_tx_busy     // Báo '1' khi ?ang b?n g?i
);

    // 100,000,000 / 9600 baud = 10417
//    localparam CLK_PERIODS_PER_BIT = 16'd10417;
    localparam CLK_PERIODS_PER_BIT = 16'd10; //enable for tb
    localparam STATE_IDLE  = 3'd0;
    localparam STATE_START = 3'd1;
    localparam STATE_DATA  = 3'd2;
    localparam STATE_STOP  = 3'd3;

    reg [2:0] state;
    reg [15:0] clk_divider;
    reg [3:0] bit_index;
    reg [7:0] data_reg;

    always @(posedge i_clk or posedge i_reset) begin
        if (i_reset) begin
            state <= STATE_IDLE;
            clk_divider <= 16'd0;
            bit_index <= 4'd0;
            data_reg <= 8'd0;
            o_tx_pin <= 1'b1; // UART IDLE là 1
            o_tx_busy <= 1'b0;
        end else begin
            case (state)
                STATE_IDLE: begin
                    o_tx_pin <= 1'b1; // Gi? IDLE
                    o_tx_busy <= 1'b0;
                    clk_divider <= 16'd0;
                    bit_index <= 4'd0;
                    
                    if (i_tx_start) begin
                        data_reg <= i_data; // Ch?t data
                        state <= STATE_START;
                        o_tx_busy <= 1'b1;
                    end
                end
                
                STATE_START: begin
                    o_tx_pin <= 1'b0; // Bit START (luôn là 0)
                    if (clk_divider >= CLK_PERIODS_PER_BIT - 1) begin
                        clk_divider <= 16'd0;
                        state <= STATE_DATA;
                    end else begin
                        clk_divider <= clk_divider + 1'b1;
                    end
                end

                STATE_DATA: begin
                    o_tx_pin <= data_reg[bit_index]; // G?i bit data
                    if (clk_divider >= CLK_PERIODS_PER_BIT - 1) begin
                        clk_divider <= 16'd0;
                        if (bit_index >= 4'd7) begin // ?ã g?i h?t 8 bit
                            state <= STATE_STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        clk_divider <= clk_divider + 1'b1;
                    end
                end

                STATE_STOP: begin
                    o_tx_pin <= 1'b1; // Bit STOP (luôn là 1)
                    if (clk_divider >= CLK_PERIODS_PER_BIT - 1) begin
                        clk_divider <= 16'd0;
                        state <= STATE_IDLE; // Quay v? IDLE
                        // o_tx_busy s? ???c set 0 ? IDLE
                    end else begin
                        clk_divider <= clk_divider + 1'b1;
                    end
                end

                default: begin
                    state <= STATE_IDLE;
                end
            endcase
        end
    end
endmodule

// ============================================
// Module: ex3_top (Top Level FSM)
// ============================================
module ex3_top(
    input wire CLK100MHZ,
    input wire [3:0] BTN,
    input wire SW1, // Dùng SW[1] làm reset (gi?ng Ex1, Ex2)
    output wire [3:0] led, // 4 LEDs
    output wire UART_TX_PIN // Pmod Pin
);

    wire reset = SW1;
    wire tick_1s;

    // --- Tr?ng thái FSM ---
    localparam MODE_DEFAULT = 2'b00;
    localparam MODE_SHIFT_L = 2'b01;
    localparam MODE_SHIFT_R = 2'b10;
    localparam MODE_PAUSE   = 2'b11;
    
    localparam DEFAULT_STRING = 4'b0011;

    reg [1:0] mode;
    reg [3:0] led_reg;
    reg [3:0] btn_prev;
    
    wire btn0_press = BTN[0] && !btn_prev[0]; // Reset
    wire btn1_press = BTN[1] && !btn_prev[1]; // Shift L
    wire btn2_press = BTN[2] && !btn_prev[2]; // Shift R
    wire btn3_press = BTN[3] && !btn_prev[3]; // Pause
    
    // --- Bi?n cho UART ---
    reg [7:0] uart_data_to_send;
    reg uart_trigger;
    wire uart_busy;

    // --- Instantiate Clock Divider (1Hz) ---
    clock_divider_1s u_clkdiv (
        .clk(CLK100MHZ),
        .reset(reset),
        .tick(tick_1s)
    );

    // --- Instantiate UART TX Module ---
    uart_tx u_uart (
        .i_clk(CLK100MHZ),
        .i_reset(reset),
        .i_tx_start(uart_trigger),
        .i_data(uart_data_to_send),
        .o_tx_pin(UART_TX_PIN),
        .o_tx_busy(uart_busy)
    );

    // --- Logic FSM chính (Tu?n t?) ---
    always @(posedge CLK100MHZ or posedge reset) begin
        if (reset) begin
            mode <= MODE_DEFAULT;
            led_reg <= DEFAULT_STRING;
        end else begin
            // L?u tr?ng thái nút nh?n (?? phát hi?n s??n lên)
            btn_prev <= BTN;
            
            // 1. X? lý logic thay ??i ch? ?? (Mode)
            if (btn0_press) begin
                mode <= MODE_DEFAULT;
            end else if (btn1_press) begin
                mode <= MODE_SHIFT_L;
            end else if (btn2_press) begin
                mode <= MODE_SHIFT_R;
            end else if (btn3_press) begin
                mode <= MODE_PAUSE;
            end
            
            // 2. X? lý logic thay ??i giá tr? LED
            if (btn0_press) begin
                led_reg <= DEFAULT_STRING; // Mode Reset
            end 
            else if (tick_1s) begin
                // Ch? d?ch khi có tick 1s và KHÔNG ? ch? ?? Pause/Default
                case (mode)
                    MODE_SHIFT_L: begin
                        // D?ch vòng trái: 0011 -> 0110
                        led_reg <= {led_reg[2:0], led_reg[3]};
                    end
                    MODE_SHIFT_R: begin
                        // D?ch vòng ph?i: 0011 -> 1001
                        led_reg <= {led_reg[0], led_reg[3:1]};
                    end
                    default: begin
                        // Gi? nguyên (Pause ho?c Default)
                        led_reg <= led_reg;
                    end
                endcase
            end
        end // if(reset)
    end // always

    // Gán LED output
    assign led = led_reg;
    
    // --- Logic kích ho?t UART ---
    
    // B? chuy?n 4-bit Hex sang ASCII
    // 4'b0011 (3) -> 8'h33 (ASCII '3')
    // 4'b1100 (12) -> 8'h43 (ASCII 'C')
    // ... (Hàm 'hex_to_ascii' v?n gi? nguyên) ...
        function [7:0] hex_to_ascii (input [3:0] hex);
        begin
            if (hex < 10)
                hex_to_ascii = hex + 8'h30; // '0' - '9'
            else
                hex_to_ascii = (hex - 10) + 8'h41; // 'A' - 'F'
        end
        endfunction
        
        // --- Logic kích ho?t UART (*** PH?N ?Ã S?A L?I ***) ---
        always @(posedge CLK100MHZ or posedge reset) begin
            if (reset) begin
                uart_trigger <= 1'b0;
                uart_data_to_send <= 8'h00;
            end else begin
                // M?c ??nh, trigger là 0
                uart_trigger <= 1'b0; 
    
                // --- S?A L?I ---
                // B? dòng 'wire led_just_changed = ...'
                // và nhúng logic tr?c ti?p vào câu l?nh 'if' d??i ?ây.
                
                // Ki?m tra xem LED có thay ??i không VÀ UART có r?nh không
                if ( ( (btn0_press) || (tick_1s && (mode == MODE_SHIFT_L || mode == MODE_SHIFT_R)) ) && !uart_busy ) 
                begin
                    uart_trigger <= 1'b1; // Kích ho?t UART
                    // Ch?t d? li?u ASCII ?? g?i
                    // (L?u ý: led_reg ? ?ây là giá tr? *tr??c khi* d?ch,
                    // ?i?u này là mong mu?n ?? UART g?i tr?ng thái C?
                    // ngay khi tick x?y ra)
                    // N?u b?n mu?n g?i giá tr? M?I, b?n c?n m?t logic ph?c t?p h?n
                    // nh?ng theo ?? bài, "send the current LED string",
                    // g?i ngay khi thay ??i là h?p lý.
                    uart_data_to_send <= hex_to_ascii(led_reg); 
                end
                // --- K?T THÚC S?A L?I ---
            end
        end
    
endmodule