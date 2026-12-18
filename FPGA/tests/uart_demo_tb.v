`timescale 1ns / 1ps
module uart_demo_tb;
    reg clk = 0;
    reg rst_n = 0;
    reg rxd = 1;
    wire txd;
    wire [15:0] led_pin;
    reg [15:0] expected_leds;
    reg [7:0] saved_chase;
    integer i;
    wire [7:0] seg_cs, seg_data_0, seg_data_1;
    integer received = 0;
    integer scan_seen = 0;
    time first_scan;
    wire vga_hs, vga_vs;
    wire [3:0] vga_r, vga_g, vga_b;
    reg [2:0] vga_modes_seen = 0;
    integer vga_frames = 0;

    uart_demo dut(
        .clk(clk), .rst_n(rst_n), .PC_Uart_rxd(rxd), .PC_Uart_txd(txd),
        .dip_pin(8'hff), .btn_pin(5'b0), .led_pin(led_pin),
        .seg_cs(seg_cs), .seg_data_0(seg_data_0), .seg_data_1(seg_data_1),
        .vga_hs_pin(vga_hs), .vga_vs_pin(vga_vs),
        .vga_R_Data_pin(vga_r), .vga_G_Data_pin(vga_g), .vga_B_Data_pin(vga_b)
    );

    always #5 clk = ~clk;
    always @(posedge clk)
        if (dut.rx_done)
            received = received + 1;
    always @(posedge clk) begin
        if (rst_n && dut.u_vga_standby.pixel_tick) begin
            if (dut.u_vga_standby.frame_end)
                vga_frames = vga_frames + 1;
            if ({vga_r, vga_g, vga_b} != 0)
                vga_modes_seen[dut.mode] = 1'b1;
        end
    end

    task send_byte;
        input [7:0] data;
        input stop_bit;
        integer i;
        begin
            rxd = 0;
            #26042;
            for (i = 0; i < 8; i = i + 1) begin
                rxd = data[i];
                #26042;
            end
            rxd = stop_bit;
            #26042;
        end
    endtask

    task check_chase_period;
        input [7:0] command;
        input [29:0] cycles;
        reg [7:0] previous_led;
        begin
            send_byte(command, 1);
            #100;
            if (dut.chase_period !== cycles)
                $fatal(1, "Command %h: expected %0d clocks, got %0d",
                    command, cycles, dut.chase_period);
            previous_led = led_pin[15:8];
            if (previous_led == 0 || led_pin[7:0] !== 8'h80)
                $fatal(1, "Chaser did not start or modified manual LEDs");
            // Jump near the terminal count to verify long intervals without simulating seconds.
            @(negedge clk);
            dut.chase_count = cycles - 2;
            @(posedge clk);
            #1;
            if (led_pin[15:8] !== previous_led)
                $fatal(1, "Command %h advanced before its interval", command);
            @(posedge clk);
            #1;
            if (led_pin !== {{previous_led[6:0], previous_led[7]}, 8'h80} ||
                dut.chase_count !== 0)
                $fatal(1, "Command %h did not advance exactly at its interval", command);
        end
    endtask

    task check_leds;
        input [15:0] expected;
        begin
            #100;
            if (led_pin !== expected)
                $fatal(1, "Expected LEDs %h, got %h", expected, led_pin);
        end
    endtask

    task check_return_idle;
        begin
            #100;
            if (dut.mode !== dut.IDLE || dut.seg_effect !== dut.SEG_READY ||
                dut.seg_timer !== 0 || dut.seg_test_data !== 0 ||
                dut.displayed_data !== 0 || led_pin !== 0 ||
                dut.chase_period !== 0 || dut.chase_count !== 0 ||
                dut.chase_reverse !== 0)
                $fatal(1, "Return did not clear the active mode and its data");
        end
    endtask

    task check_value;
        input [7:0] expected;
        input integer expected_count;
        input [2:0] expected_mode;
        begin
            #100;
            if (dut.displayed_data !== expected || received !== expected_count)
                $fatal(1, "Expected byte %0d, count %0d; got %0d, count %0d",
                    expected, expected_count, dut.displayed_data, received);
            if (dut.mode !== expected_mode)
                $fatal(1, "Expected mode %0d, got %0d", expected_mode, dut.mode);
        end
    endtask

    task check_scan;
        input [63:0] expected_segments;
        reg [7:0] expected_segment;
        reg [7:0] seen;
        begin
            seen = 0;
            scan_seen = 0;
            repeat (9) begin
                @(posedge dut.clkout_1kHZ);
                #10;
                if (scan_seen == 0)
                    first_scan = $time;
                else if (scan_seen == 1 && $time - first_scan != 1000000)
                    $fatal(1, "Scan clock period is not 1 ms");
                scan_seen = scan_seen + 1;
                case (seg_cs)
                    8'h80: expected_segment = expected_segments[7:0];
                    8'h40: expected_segment = expected_segments[15:8];
                    8'h20: expected_segment = expected_segments[23:16];
                    8'h10: expected_segment = expected_segments[31:24];
                    8'h08: expected_segment = expected_segments[39:32];
                    8'h04: expected_segment = expected_segments[47:40];
                    8'h02: expected_segment = expected_segments[55:48];
                    8'h01: expected_segment = expected_segments[63:56];
                    default: $fatal(1, "Invalid digit select %h", seg_cs);
                endcase
                seen = seen | seg_cs;
                if (seg_data_0 !== expected_segment || seg_data_1 !== expected_segment)
                    $fatal(1, "Digit select %h: expected %h, got %h/%h",
                        seg_cs, expected_segment, seg_data_0, seg_data_1);
            end
            if (seen !== 8'hff)
                $fatal(1, "Not all eight digits were scanned");
        end
    endtask

    task check_effect_scan;
        input [1:0] effect;
        input [5:0] position;
        reg [7:0] expected_segments;
        reg [7:0] seen;
        begin
            seen = 0;
            repeat (8) begin
                @(posedge dut.clkout_1kHZ);
                #10;
                if (effect == 1 && seg_cs == (8'h01 << (position / 8)))
                    expected_segments = 8'h01 << (position % 8);
                else if (effect == 2)
                    expected_segments = 8'hff;
                else
                    expected_segments = 8'h00;
                seen = seen | seg_cs;
                if (seg_data_0 !== expected_segments || seg_data_1 !== expected_segments)
                    $fatal(1, "Effect %0d position %0d digit %h: expected %h, got %h/%h",
                        effect, position, seg_cs, expected_segments, seg_data_0, seg_data_1);
            end
            if (seen !== 8'hff)
                $fatal(1, "Effect did not scan every digit");
        end
    endtask

    task effect_tick;
        input [25:0] terminal;
        begin
            @(negedge clk);
            dut.seg_timer = terminal - 1'b1;
            @(posedge clk);
            #1;
            if (dut.seg_timer !== terminal)
                $fatal(1, "Effect timer ended one cycle early");
            @(posedge clk);
            #1;
            if (dut.seg_timer !== 0)
                $fatal(1, "Effect timer did not end at the requested cycle");
        end
    endtask

    task check_flash;
        integer phase;
        begin
            if (dut.seg_effect !== dut.SEG_FLASH)
                $fatal(1, "Expected flash sequence");
            for (phase = 0; phase < 4; phase = phase + 1) begin
                if (dut.flash_phase !== phase)
                    $fatal(1, "Wrong flash phase");
                if ((phase % 2) == 0)
                    check_effect_scan(2, 0);
                else
                    check_effect_scan(3, 0);
                effect_tick(26'd49999999);
            end
            if (dut.seg_effect !== dut.SEG_READY || dut.seg_test_data !== 0)
                $fatal(1, "Flash did not finish in ready state with zero data");
            check_scan(64'h5b_3f_3f_3f_3f_3f_3f_3f);
        end
    endtask

    initial begin
        #100;
        rst_n = 1;
        #1000;
        if (txd !== 1)
            $fatal(1, "Unused TX line must be idle high");
        check_value(8'd0, 0, 0);
        check_leds(16'h0000);
        check_scan(64'h3f_3f_3f_3f_3f_3f_3f_3f);

        send_byte(8'h31, 1);
        check_value(8'd49, 1, 0);
        send_byte(8'h00, 1);
        check_value(8'd0, 2, 0);
        send_byte(8'h0b, 1);
        check_value(8'd11, 3, 0);
        send_byte(8'h11, 1);
        check_value(8'd17, 4, 0);
        check_leds(16'h0000);
        send_byte(8'h01, 1);
        check_value(8'd1, 5, 1);
        check_leds(16'h0100);
        send_byte(8'hff, 1);
        check_value(8'd255, 6, 1);

        send_byte(8'h00, 0);
        rxd = 1;
        #26042;
        check_value(8'd255, 6, 1);

        send_byte(8'h00, 1);
        check_value(8'd0, 7, 0);
        check_scan(64'h3f_3f_3f_3f_3f_3f_3f_3f);
        send_byte(8'hff, 1);
        check_value(8'd255, 8, 0);
        send_byte(8'h01, 1);
        send_byte(8'hff, 1);
        check_value(8'd255, 10, 1);

        check_scan(64'h06_3f_3f_3f_3f_5b_6d_6d);

        expected_leds = 16'h0100;
        for (i = 0; i < 8; i = i + 1) begin
            send_byte(8'h10 + i, 1);
            expected_leds = expected_leds | (16'h0001 << i);
            check_value(8'h10 + i, 11 + i, 1);
            check_leds(expected_leds);
        end

        send_byte(8'h10, 0);
        rxd = 1;
        #26042;
        check_value(8'h17, 18, 1);
        check_leds(16'h01ff);

        for (i = 7; i >= 0; i = i - 1) begin
            send_byte(8'h10 + i, 1);
            expected_leds = expected_leds ^ (16'h0001 << i);
            check_value(8'h10 + i, 26 - i, 1);
            check_leds(expected_leds);
        end
        send_byte(8'h0f, 1);
        send_byte(8'h18, 1);
        check_value(8'h18, 28, 1);
        check_leds(16'h0100);

        send_byte(8'h10, 1);
        send_byte(8'h11, 1);
        check_value(8'h11, 30, 1);
        check_leds(16'h0103);
        send_byte(8'h00, 1);
        check_value(8'h00, 31, 0);
        check_leds(16'h0000);
        send_byte(8'h10, 1);
        check_value(8'h10, 32, 0);
        check_leds(16'h0000);
        send_byte(8'h01, 1);
        check_value(8'h01, 33, 1);
        check_leds(16'h0100);
        send_byte(8'h17, 1);
        check_value(8'h17, 34, 1);
        check_leds(16'h0180);

        check_chase_period(8'h21, 30'd1000000000);
        check_chase_period(8'h22, 30'd500000000);
        check_chase_period(8'h23, 30'd300000000);
        check_chase_period(8'h24, 30'd100000000);
        check_chase_period(8'h25, 30'd50000000);
        check_chase_period(8'h26, 30'd10000000);
        check_chase_period(8'h27, 30'd5000000);
        check_chase_period(8'h28, 30'd1000000);
        check_chase_period(8'h29, 30'd500000);
        check_chase_period(8'h30, 30'd100000);

        send_byte(8'h20, 1);
        #100;
        saved_chase = led_pin[15:8];
        repeat (110000) @(posedge clk);
        check_leds({saved_chase, 8'h80});
        if (dut.chase_period !== 0 || dut.chase_count !== 0)
            $fatal(1, "Pause did not stop the timer");
        send_byte(8'h2a, 1);
        check_leds({saved_chase, 8'h80});
        if (dut.chase_period !== 0 || dut.chase_reverse !== 1)
            $fatal(1, "Paused reversal did not retain speed and change direction");
        send_byte(8'h2a, 1);
        check_leds({saved_chase, 8'h80});
        if (dut.chase_reverse !== 0)
            $fatal(1, "Second reversal did not restore forward direction");

        send_byte(8'h30, 1);
        check_leds({saved_chase, 8'h80});
        @(negedge clk);
        dut.chase_count = 0;
        repeat (99999) begin
            @(posedge clk);
            #1;
            if (led_pin[15:8] !== saved_chase)
                $fatal(1, "Fastest speed advanced before 1 ms");
        end
        @(posedge clk);
        #1;
        if (led_pin[15:8] !== {saved_chase[6:0], saved_chase[7]})
            $fatal(1, "Fastest speed did not advance after exactly 1 ms");

        send_byte(8'h20, 1);
        #100;
        saved_chase = led_pin[15:8];
        send_byte(8'h30, 0);
        rxd = 1;
        #26042;
        if (dut.chase_period !== 0)
            $fatal(1, "Invalid UART frame restarted the chaser");
        send_byte(8'h10, 1);
        check_leds({saved_chase, 8'h81});
        send_byte(8'h30, 1);
        send_byte(8'h00, 1);
        check_value(8'h00, 52, 0);
        check_leds(16'h0000);
        send_byte(8'h30, 1);
        check_leds(16'h0000);
        send_byte(8'h01, 1);
        send_byte(8'h20, 1);
        check_leds(16'h0100);
        send_byte(8'h2a, 1);
        check_leds(16'h0100);
        send_byte(8'h21, 1);
        check_leds(16'h0100);
        @(negedge clk);
        dut.chase_count = 30'd999999999;
        @(posedge clk);
        #1;
        check_leds(16'h8000);
        send_byte(8'h2a, 1);
        check_leds(16'h8000);
        if (dut.chase_period !== 30'd1000000000 || dut.chase_reverse !== 0)
            $fatal(1, "Running reversal changed speed or did not change direction");
        @(negedge clk);
        dut.chase_count = 30'd999999999;
        @(posedge clk);
        #1;
        check_leds(16'h0100);
        send_byte(8'h2a, 0);
        rxd = 1;
        #26042;
        if (dut.chase_reverse !== 0)
            $fatal(1, "Invalid UART frame reversed direction");
        send_byte(8'h2a, 1);
        send_byte(8'h00, 1);
        check_leds(16'h0000);
        send_byte(8'h01, 1);
        check_leds(16'h0100);
        if (dut.chase_period !== 0 || dut.chase_reverse !== 0)
            $fatal(1, "Reentry did not restore a paused forward chaser");
        send_byte(8'h30, 1);
        @(negedge clk);
        dut.chase_count = 30'd99999;
        @(posedge clk);
        #1;
        check_leds(16'h0200);
        fork
            send_byte(8'h2a, 1);
            begin
                @(posedge dut.rx_done);
                @(negedge clk);
                dut.chase_count = 30'd99999;
            end
        join
        check_leds(16'h0100);
        if (dut.chase_reverse !== 1 || dut.chase_period !== 30'd100000)
            $fatal(1, "Reversal coinciding with a step did not use the new direction");
        rst_n = 0;
        #100;
        check_value(8'd0, 63, 0);
        check_leds(16'h0000);
        if (dut.chase_reverse !== 0)
            $fatal(1, "Reset did not clear the direction");

        rst_n = 1;
        #1000;
        send_byte(8'h02, 1);
        check_value(8'h02, 64, 2);
        check_leds(16'h0000);
        check_scan(64'h5b_3f_3f_3f_3f_3f_3f_3f);

        send_byte("1", 1);
        check_value("1", 65, 2);
        if (dut.seg_test_data !== 16'h0001)
            $fatal(1, "First ASCII digit was not shifted in");
        send_byte("2", 1);
        send_byte("A", 1);
        send_byte("F", 1);
        check_value("F", 68, 2);
        if (dut.seg_test_data !== 16'h12af)
            $fatal(1, "Expected 12AF after four digits");
        check_scan(64'h5b_3f_3f_3f_06_5b_77_71);

        send_byte("0", 1);
        send_byte("b", 1);
        check_value("b", 70, 2);
        if (dut.seg_test_data !== 16'haf0b)
            $fatal(1, "Expected AF0b after shifting additional digits");
        check_scan(64'h5b_3f_3f_3f_77_71_3f_7c);
        send_byte("G", 1);
        send_byte(8'h01, 1);
        check_value(8'h01, 72, 2);
        if (dut.seg_test_data !== 16'haf0b)
            $fatal(1, "Invalid data changed the displayed hexadecimal digits");
        send_byte("1", 0);
        rxd = 1;
        #26042;
        if (dut.seg_test_data !== 16'haf0b || dut.mode !== 2)
            $fatal(1, "Invalid UART frame changed the display");
        send_byte(8'h00, 1);
        check_value(8'h00, 73, 0);
        check_leds(16'h0000);
        if (dut.seg_test_data !== 0)
            $fatal(1, "IDLE did not clear the SEG_TEST data");
        send_byte(8'h02, 1);
        check_value(8'h02, 74, 2);
        if (dut.seg_test_data !== 0)
            $fatal(1, "SEG_TEST reentry did not clear the display");
        rst_n = 0;
        #100;
        check_value(8'd0, 74, 0);
        if (dut.seg_test_data !== 0)
            $fatal(1, "Reset did not clear SEG_TEST data");

        rst_n = 1;
        #1000;
        send_byte(8'h02, 1);
        send_byte("A", 1);
        send_byte("1", 1);
        send_byte("F", 1);
        send_byte("5", 1);
        send_byte(8'ha1, 1);
        if (dut.seg_effect !== dut.SEG_SWEEP || dut.sweep_index !== 0)
            $fatal(1, "Sweep did not begin at leftmost A");
        send_byte(8'ha2, 1);
        send_byte("9", 1);
        if (dut.seg_effect !== dut.SEG_SWEEP || dut.seg_test_data !== 16'ha1f5)
            $fatal(1, "Sweep accepted a busy command or data");
        for (i = 0; i < 64; i = i + 1) begin
            if (dut.sweep_index !== i)
                $fatal(1, "Wrong sweep position: %0d, expected %0d", dut.sweep_index, i);
            check_effect_scan(1, i);
            effect_tick(26'd19999999);
        end
        check_flash();

        send_byte("0", 1);
        send_byte("0", 1);
        send_byte("1", 1);
        send_byte("0", 1);
        send_byte(8'ha2, 1);
        if (dut.seg_effect !== dut.SEG_COUNTDOWN || dut.seg_test_data !== 16'h0010)
            $fatal(1, "Countdown did not start at hexadecimal 0010");
        send_byte(8'ha1, 1);
        send_byte("F", 1);
        if (dut.seg_effect !== dut.SEG_COUNTDOWN || dut.seg_test_data !== 16'h0010)
            $fatal(1, "Countdown accepted a busy command or data");
        effect_tick(26'd9999999);
        if (dut.seg_test_data !== 16'h000f)
            $fatal(1, "Countdown did not decrement 0010 to 000F");
        check_scan(64'h5b_3f_3f_3f_3f_3f_3f_71);
        send_byte(8'h00, 1);
        if (dut.mode !== 0 || dut.seg_effect !== dut.SEG_READY)
            $fatal(1, "Emergency did not interrupt countdown");
        check_leds(16'h0000);

        send_byte(8'h02, 1);
        send_byte("0", 1);
        send_byte("0", 1);
        send_byte("0", 1);
        send_byte("2", 1);
        send_byte(8'ha2, 1);
        effect_tick(26'd9999999);
        if (dut.seg_test_data !== 16'h0001)
            $fatal(1, "Countdown did not decrement to one");
        effect_tick(26'd9999999);
        if (dut.seg_test_data !== 16'h0000)
            $fatal(1, "Countdown did not decrement to zero");
        check_flash();
        send_byte(8'ha2, 1);
        if (dut.seg_effect !== dut.SEG_FLASH)
            $fatal(1, "Zero countdown did not start flashing immediately");
        send_byte(8'ha1, 1);
        if (dut.seg_effect !== dut.SEG_FLASH)
            $fatal(1, "Flash accepted a new sweep command");
        send_byte(8'h00, 1);
        if (dut.mode !== 0 || dut.seg_effect !== dut.SEG_READY)
            $fatal(1, "Emergency did not interrupt flashing");
        send_byte(8'h02, 1);
        send_byte(8'ha1, 1);
        send_byte(8'h00, 1);
        if (dut.mode !== 0 || dut.seg_effect !== dut.SEG_READY)
            $fatal(1, "Emergency did not interrupt sweep");

        send_byte(8'hf0, 1);
        check_return_idle();
        send_byte(8'h01, 1);
        send_byte(8'h10, 1);
        send_byte(8'h2a, 1);
        send_byte(8'h30, 1);
        send_byte(8'hf0, 0);
        rxd = 1;
        #26042;
        if (dut.mode !== dut.LED_TEST || dut.chase_period !== 30'd100000)
            $fatal(1, "Invalid return frame stopped LED_TEST");
        send_byte(8'hf0, 1);
        check_return_idle();
        send_byte(8'h02, 1);
        send_byte("A", 1);
        send_byte("B", 1);
        if (dut.seg_test_data !== 16'h00ab)
            $fatal(1, "Partial SEG input not received");
        send_byte(8'hf0, 1);
        check_return_idle();
        send_byte(8'h02, 1);
        send_byte("1", 1);
        if (dut.seg_test_data !== 16'h0001)
            $fatal(1, "Return did not clear partial SEG input on reentry");
        send_byte(8'ha1, 1);
        if (dut.seg_effect !== dut.SEG_SWEEP)
            $fatal(1, "Sweep not started");
        send_byte(8'hf0, 1);
        check_return_idle();

        send_byte(8'h02, 1);
        send_byte("1", 1);
        send_byte(8'ha2, 1);
        fork
            send_byte(8'hf0, 1);
            begin
                @(posedge dut.rx_done);
                @(negedge clk);
                dut.seg_timer = 26'd9999999;
            end
        join
        check_return_idle();

        send_byte(8'h02, 1);
        send_byte(8'ha2, 1);
        if (dut.seg_effect !== dut.SEG_FLASH)
            $fatal(1, "Flash not started");
        fork
            send_byte(8'hf0, 1);
            begin
                @(posedge dut.rx_done);
                @(negedge clk);
                dut.flash_phase = 3;
                dut.seg_timer = 26'd49999999;
            end
        join
        check_return_idle();
        send_byte(8'h01, 1);
        if (dut.mode !== dut.LED_TEST || led_pin !== 16'h0100)
            $fatal(1, "Cannot select LED_TEST after return");
        send_byte(8'hf0, 1);
        send_byte(8'h02, 1);
        if (dut.mode !== dut.SEG_TEST || dut.seg_test_data !== 0)
            $fatal(1, "Cannot select SEG_TEST immediately after return");
        if (vga_modes_seen !== 3'b111 || vga_frames < 5)
            $fatal(1, "VGA standby was not visible and running in all three modes");
        $display("PASS: return, timer boundaries, UART reentry, sweep, countdown, emergency, existing modes and VGA");
        $finish;
    end
endmodule
