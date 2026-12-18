`timescale 1ns / 1ps
module adc_integration_tb;
    reg clk = 0, rst_n = 0, rxd = 1;
    wire txd;
    wire [15:0] leds;
    wire [7:0] received;
    uart_demo dut(.clk(clk), .rst_n(rst_n), .PC_Uart_rxd(rxd), .PC_Uart_txd(txd),
        .XADC_AUX_v_p(1'b0), .XADC_AUX_v_n(1'b0), .dip_pin(8'hff),
        .btn_pin(5'b0), .led_pin(leds));
    defparam dut.u_adc_monitor.UPDATE_CYCLES = 200000;
    always #5 clk = ~clk;
    reg [7:0] data;

    task send_byte;
        input [7:0] value;
        integer i;
        begin
            rxd = 0; #26042;
            for (i = 0; i < 8; i = i + 1) begin rxd = value[i]; #26042; end
            rxd = 1; #26042;
        end
    endtask

    task expect_byte;
        input [7:0] expected;
        integer i;
        begin
            @(negedge txd);
            #13020;
            if (txd !== 0) $fatal(1, "Bad UART start");
            for (i = 0; i < 8; i = i + 1) begin
                #26040; data[i] = txd;
            end
            #26040;
            if (txd !== 1 || data !== expected)
                $fatal(1, "UART expected %h got %h stop=%b", expected, data, txd);
        end
    endtask

    initial begin
        force dut.adc_valid = 0;
        force dut.adc_sample = 12'hfff;
        #100; rst_n = 1; #1000;
        send_byte(8'h05);
        if (dut.mode !== dut.ADC_MONITOR || leds !== 0 || txd !== 1)
            $fatal(1, "ADC entry or invalid sample behavior failed");
        if (dut.u_vga_standby.spectrum_active !== 1'b1)
            $fatal(1, "ADC mode did not enable the VGA spectrum layer");
        @(negedge clk);
        dut.u_vga_standby.x_cnt = 10'd244;
        dut.u_vga_standby.y_cnt = 10'd451;
        dut.u_vga_standby.pixel_div = 2'd3;
        @(posedge clk); #1;
        if ({dut.vga_R_Data_pin, dut.vga_G_Data_pin, dut.vga_B_Data_pin} !== 12'h888)
            $fatal(1, "ADC mode did not replace the standby image with the spectrum axis");
        @(negedge clk); force dut.adc_valid = 1;
        expect_byte("@"); expect_byte("F"); expect_byte("F"); expect_byte("F");
        expect_byte("4"); expect_byte("6"); expect_byte("#");
        if (leds !== 16'h00ff) $fatal(1, "ADC full scale LEDs incorrect");
        @(negedge txd);
        send_byte(8'hf0);
        if (dut.mode !== dut.IDLE || leds !== 0 || txd !== 1)
            $fatal(1, "Return did not stop active transmission");
        send_byte(8'h05);
        if (dut.mode !== dut.ADC_MONITOR) $fatal(1, "ADC re-entry failed");
        send_byte(8'h00);
        if (dut.mode !== dut.IDLE || leds !== 0 || txd !== 1)
            $fatal(1, "Disconnect did not stop ADC");
        $display("PASS: real UART ADC entry, 38400 TX, LEDs, return and disconnect");
        $finish;
    end
    initial begin #10000000; $fatal(1, "Test timeout"); end
endmodule
