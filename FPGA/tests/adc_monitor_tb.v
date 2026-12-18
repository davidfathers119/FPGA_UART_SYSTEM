`timescale 1ns / 1ps
module adc_monitor_tb;
    reg clk = 0, rst_n = 0, active = 0, valid = 0;
    reg [11:0] sample = 0;
    wire tx;
    wire [7:0] leds;
    integer i;
    reg [7:0] received;
    adc_monitor #(.BIT_CYCLES(16), .UPDATE_CYCLES(1500)) dut(
        .clk(clk), .rst_n(rst_n), .active(active), .sample(sample),
        .sample_valid(valid), .tx(tx), .leds(leds)
    );
    always #5 clk = ~clk;

    task check_led;
        input [11:0] value;
        input [7:0] expected;
        begin
            @(negedge clk); sample = value;
            #1;
            if (leds !== expected) $fatal(1, "sample=%d LEDs=%h expected=%h", value, leds, expected);
        end
    endtask

    task read_byte;
        output [7:0] data;
        integer bit_index;
        begin
            @(negedge tx);
            #80;
            if (tx !== 0) $fatal(1, "Missing UART start bit");
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                #160;
                data[bit_index] = tx;
            end
            #160;
            if (tx !== 1) $fatal(1, "Missing UART stop bit");
        end
    endtask

    task expect_byte;
        input [7:0] expected;
        begin
            read_byte(received);
            if (received !== expected) $fatal(1, "UART expected %h got %h", expected, received);
        end
    endtask

    initial begin
        #20; @(negedge clk); rst_n = 1; active = 1;
        repeat (20) @(negedge clk);
        if (tx !== 1 || leds !== 0) $fatal(1, "Invalid sample must not be sent");
        valid = 1;
        check_led(0, 8'h00);
        for (i = 0; i < 8; i = i + 1) begin
            check_led(i * 512, (1 << i) - 1);
            check_led(i * 512 + 1, (1 << (i + 1)) - 1);
        end
        check_led(4094, 8'hff);
        check_led(4095, 8'hff);
        @(negedge clk); active = 0; sample = 12'h5a3;
        @(negedge clk);
        if (tx !== 1 || leds !== 0) $fatal(1, "Inactive ADC must be quiet");
        active = 1;
        expect_byte("@");
        @(negedge clk); sample = 12'hfff;
        expect_byte("5"); expect_byte("A"); expect_byte("3");
        expect_byte("4"); expect_byte("7"); expect_byte("#");
        expect_byte("@"); expect_byte("F"); expect_byte("F"); expect_byte("F");
        expect_byte("4"); expect_byte("6"); expect_byte("#");
        @(negedge tx);
        @(negedge clk); active = 0;
        @(posedge clk); #1;
        if (tx !== 1 || leds !== 0 || dut.bits_left !== 0)
            $fatal(1, "Exit did not abort transmission and clear LEDs");
        $display("PASS: LED thresholds, invalid samples, UART snapshot/checksum and exit");
        $finish;
    end
    initial begin #2000000; $fatal(1, "Test timeout"); end
endmodule
