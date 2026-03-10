// ============================================
// Module: clock_divider_slow
// (Không thay ??i)
// ============================================
module clock_divider_slow(
    input wire clk, // 100MHz CLK100MHZ
    input wire reset,
    output reg tick
);

    reg [25:0] count;
    // 100,000,000 / 25,000,000 = 4Hz (T?c ?? cu?n)
//    localparam MAX_COUNT = 26'd25_000_000; 
    localparam MAX_COUNT = 26'd100; //enable for tb

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            count <= 26'd0;
            tick <= 1'b0;
        end else begin
            if (count >= MAX_COUNT - 1) begin
                count <= 26'd0;
                tick <= 1'b1;
            end else begin
                count <= count + 1'b1;
                tick <= 1'b0;
            end
        end
    end
endmodule

// ============================================
// Module: effect_fsm
// FSM cho hi?u ?ng 4-digit BCD
// (*** PH?N ?Ã S?A L?I ***)
// ============================================
module effect_fsm(
    input wire clk,
    input wire reset,
    input wire tick,
    input wire mode,
    output reg [3:0] d3_data, // SEG_A
    output reg [3:0] d2_data, // SEG_B
    output reg [3:0] d1_data, // SEG_C
    output reg [3:0] d0_data  // SEG_D
);

    // --- H?ng s? ---
    localparam TWO   = 4'd2;
    localparam FIVE  = 4'd5;
    localparam BLANK = 4'd15; // 1111 = T?t (Gi? s?)
    
    // --- Thanh ghi tr?ng thái ---
    reg [2:0] e1_state; // Tr?ng thái Effect 1
    reg [1:0] e2_pos;   // V? trí Effect 2
    reg e2_dir;         // H??ng Effect 2 (0=Ph?i, 1=Trái)
    reg mode_prev;      // Tr?ng thái 'mode' c?a chu k? tr??c
    
    // --- Kh?i Logic Tu?n t? (C?p nh?t tr?ng thái) ---
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            // Reset t?t c? các tr?ng thái v? giá tr? ban ??u
            e1_state  <= 3'd0;
            e2_pos    <= 2'd0;
            e2_dir    <= 1'b0; // B?t ??u ?i sang ph?i
            mode_prev <= 1'b0;
        end else begin
            // L?u tr?ng thái 'mode' c?a chu k? này ?? so sánh ? chu k? sau
            mode_prev <= mode;
            
            // 1. Ki?m tra xem công t?c 'mode' có v?a b? g?t không
            if (mode != mode_prev) begin
                // N?u mode v?a thay ??i, reset FSM v? tr?ng thái ??u
                e1_state <= 3'd0;
                e2_pos   <= 2'd0;
                e2_dir   <= 1'b0;
            end
            // 2. N?u mode không ??i, ch? c?p nh?t tr?ng thái khi có 'tick' ch?m
            else if (tick) begin
                
                // --- Logic cho Effect 1 (Scroll) ---
                if (mode == 1'b0) begin
                    if (e1_state == 3'd5) begin
                        e1_state <= 3'd0; // Quay vòng
                    end else begin
                        e1_state <= e1_state + 1'b1;
                    end
                end
                // --- Logic cho Effect 2 (Bounce) ---
                else begin // (mode == 1'b1)
                    if (e2_dir == 1'b0) begin // ?ang ?i sang ph?i
                        if (e2_pos == 2'd2) begin // ?ã t?i biên ph?i "--25"
                            e2_dir <= 1'b1;     // ??i h??ng (Trái)
                            e2_pos <= 2'd1;     // Lùi v? "-25-"
                        end else begin
                            e2_pos <= e2_pos + 1'b1; // Ti?p t?c ?i sang ph?i
                        end
                    end else begin // ?ang ?i sang trái (e2_dir == 1'b1)
                        if (e2_pos == 2'd0) begin // ?ã t?i biên trái "25--"
                            e2_dir <= 1'b0;     // ??i h??ng (Ph?i)
                            e2_pos <= 2'd1;     // Ti?n lên "-25-"
                        end else begin
                            e2_pos <= e2_pos - 1'b1; // Ti?p t?c ?i sang trái
                        end
                    end
                end
                
            end // if (tick)
        end // if (reset)
    end // always @(posedge clk)
    
    // --- Kh?i Logic T? h?p (Gán ??u ra) ---
    always @(*) begin
        // 1. ??t giá tr? m?c ??nh (R?T QUAN TR?NG)
        // ?i?u này ng?n vi?c t?o ra ch?t (latch) và là m?t th?c hành t?t
        d3_data = BLANK;
        d2_data = BLANK;
        d1_data = BLANK;
        d0_data = BLANK;
        
        if (mode == 1'b0) begin
            // --- Gán Output cho Effect 1 (Scroll) ---
            case (e1_state)
                3'd0:   begin /* T?t c? là BLANK (m?c ??nh) */ end
                3'd1:   begin d3_data = TWO; end
                3'd2:   begin d3_data = TWO; d2_data = FIVE; end
                3'd3:   begin d2_data = TWO; d1_data = FIVE; end
                3'd4:   begin d1_data = TWO; d0_data = FIVE; end
                3'd5:   begin d0_data = TWO; end
                default: begin /* T?t c? là BLANK (m?c ??nh) */ end
            endcase
        end else begin
            // --- Gán Output cho Effect 2 (Bounce) ---
            case (e2_pos)
                2'd0:   begin d3_data = TWO; d2_data = FIVE; end
                2'd1:   begin d2_data = TWO; d1_data = FIVE; end
                2'd2:   begin d1_data = TWO; d0_data = FIVE; end
                default: begin /* T?t c? là BLANK (m?c ??nh) */ end
            endcase
        end
    end // always @(*)
    
endmodule

// ============================================
// Module: ex2_top (Top Level)
// (Không thay ??i)
// ============================================
module ex2_top(
    input wire CLK100MHZ,
    input wire [3:0] BTN, // Không dùng
    input wire [1:0] SW,
    output wire [2:0] A_RGB, // Ch? báo mode
    output wire [2:0] B_RGB, // T?t
    output wire [3:0] SEG_A, // BCD Digit 0 (Ph?i nh?t - CK_IO26-29)
    output wire [3:0] SEG_B, // BCD Digit 1 (CK_IO30-33)
    output wire [3:0] SEG_C, // BCD Digit 2 (CK_IO34-37)
    output wire [3:0] SEG_D  // BCD Digit 3 (Trái nh?t - CK_IO38-41)
);

    wire reset = SW[1]; // SW[1] là reset
    wire mode = SW[0];  // SW[0] ch?n hi?u ?ng
    wire tick;

    // Instantiate Clock Divider
    clock_divider_slow u_clkdiv (
        .clk(CLK100MHZ),
        .reset(reset),
        .tick(tick)
    );

    // Instantiate FSM
    // Gán ??u ra FSM tr?c ti?p vào các c?ng SEG BCD
    //
    // === ?ÂY LÀ PH?N S?A L?I ===
    // Logic 'd3_data' (Trái nh?t) c?a FSM ???c n?i v?i 'SEG_D'
    // Logic 'd0_data' (Ph?i nh?t) c?a FSM ???c n?i v?i 'SEG_A'
    //
    effect_fsm u_fsm (
        .clk(CLK100MHZ),
        .reset(reset),
        .tick(tick),
        .mode(mode),
        .d3_data(SEG_D), // N?i d3_data -> SEG_D (Trái nh?t)
        .d2_data(SEG_C), // N?i d2_data -> SEG_C
        .d1_data(SEG_B), // N?i d1_data -> SEG_B
        .d0_data(SEG_A)  // N?i d0_data -> SEG_A (Ph?i nh?t)
    );
    // === K?T THÚC S?A L?I ===

    // Dùng A_RGB làm ch? báo mode:
    // Mode 0 (Effect 1: Scroll) = Green (010)
    // Mode 1 (Effect 2: Bounce) = Blue (001)
    assign A_RGB = (mode == 1'b0) ? 3'b010 : 3'b001;
    assign B_RGB = 3'b000; // T?t LED B

endmodule