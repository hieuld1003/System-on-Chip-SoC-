`timescale 1ns / 1ps

module ex3_tb;

    // --- Inputs ---
    reg CLK100MHZ;
    reg [3:0] BTN;
    reg SW1;

    // --- Outputs ---
    wire [3:0] led;
    wire UART_TX_PIN;

    // --- Instantiate the Unit Under Test (UUT) ---
    ex3_top uut (
        .CLK100MHZ(CLK100MHZ),
        .BTN(BTN),
        .SW1(SW1),
        .led(led),
        .UART_TX_PIN(UART_TX_PIN)
    );

    // --- Clock Generator (100MHz = 10ns period) ---
    localparam CLK_PERIOD = 10;
    initial begin
        CLK100MHZ = 0;
        forever #(CLK_PERIOD / 2) CLK100MHZ = ~CLK100MHZ;
    end
    
    // --- ??nh ngh?a th?i gian mô ph?ng ---
    // 1 tick = 1000ns (ph?i kh?p v?i MAX_COUNT = 100 trong clock_divider)
    localparam TICK_TIME = 1000;
    
    // Hàm (task) mô ph?ng vi?c nh?n nút (nh?n và th?)
    task press_button;
        input [3:0] button_index;
        begin
            @(posedge CLK100MHZ);
            BTN[button_index] = 1; // Nh?n
            #(CLK_PERIOD * 5);     // Gi? trong 50ns
            BTN[button_index] = 0; // Th?
            @(posedge CLK100MHZ);
        end
    endtask

    // --- Stimulus (K?ch b?n mô ph?ng ?ã rút ng?n) ---
    initial begin
        $display("--- B?t ??u mô ph?ng Testbench (T?c ?? nhanh) ---");
        
        // 1. Kh?i t?o & Reset
        BTN = 4'b0000;
        SW1 = 1'b1; // Kích ho?t Reset
        #(100);     // Gi? reset
        SW1 = 1'b0; // Nh? Reset
        $display("At time %t: Nh? Reset. LED = %b", $time, led); // S? là 0011
        
        // Ch? 1.5 giây (t??ng ???ng ~ 1-2 ticks)
        // Ch? 2 ticks cho ch?c
        #(2 * TICK_TIME);
        $display("At time %t: Ch? 2 ticks (Mode DEFAULT). LED = %b", $time, led); // V?n là 0011

        // 2. Kích ho?t Shift Left (BTN[1])
        $display("At time %t: Nh?n BTN[1] (Shift Left).", $time);
        press_button(1);
        
        // Ch? 3.5 giây (t??ng ???ng ~ 3-4 ticks)
        // Ch? 4 ticks ?? xem 3 l?n d?ch
        #(4 * TICK_TIME);
        $display("At time %t: Sau 4 ticks d?ch trái. LED = %b", $time, led); // 0011->0110->1100->1001

        // 3. Kích ho?t Shift Right (BTN[2])
        $display("At time %t: Nh?n BTN[2] (Shift Right).", $time);
        press_button(2);

        // Ch? 2.5 giây (t??ng ???ng ~ 2-3 ticks)
        // Ch? 3 ticks ?? xem 2 l?n d?ch
        #(3 * TICK_TIME);
        $display("At time %t: Sau 3 ticks d?ch ph?i. LED = %b", $time, led); // 1001->1100->0110

        // 4. Kích ho?t Pause (BTN[3])
        $display("At time %t: Nh?n BTN[3] (Pause).", $time);
        press_button(3);
        
        // Ch? 2.5 giây (t??ng ???ng ~ 2-3 ticks)
        // Ch? 3 ticks, LED không ???c thay ??i
        #(3 * TICK_TIME);
        $display("At time %t: Sau 3 ticks (Pause). LED = %b", $time, led); // V?n là 0110
        
        // 5. Kích ho?t Mode Reset (BTN[0])
        $display("At time %t: Nh?n BTN[0] (Mode Reset).", $time);
        press_button(0);
        $display("At time %t: Sau khi nh?n Reset. LED = %b", $time, led); // Ph?i v? 0011 ngay

        #(100);
        $display("At time %t: Mô ph?ng hoàn t?t.", $time);
        $finish;
    end
    
    // --- Monitor (Theo dõi ??u ra) ---
    initial begin
        $monitor("Time=%t | Reset=%b | BTN=%b | led=%b | UART_TX=%b",
                 $time, SW1, BTN, led, UART_TX_PIN);
    end

endmodule