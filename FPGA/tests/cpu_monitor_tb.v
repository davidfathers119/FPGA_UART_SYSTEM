`timescale 1ns / 1ps
module cpu_monitor_tb;
    reg clk = 0, rst_n = 0, rxd = 1;
    reg [4:0] buttons = 0;
    wire [7:0] seg_cs, seg0, seg1;
    integer i;
    reg [391:0] payload;
    reg [7:0] checksum, ch;
    uart_demo dut(.clk(clk), .rst_n(rst_n), .PC_Uart_rxd(rxd), .dip_pin(8'hff),
        .btn_pin(buttons), .seg_cs(seg_cs), .seg_data_0(seg0), .seg_data_1(seg1));
    always #5 clk = ~clk;

    task send_byte;
        input [7:0] data;
        integer bit_index;
        begin
            rxd = 0;
            #26042;
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                rxd = data[bit_index];
                #26042;
            end
            rxd = 1;
            #26042;
        end
    endtask

    function [7:0] hex_ascii;
        input [3:0] nibble;
        begin
            hex_ascii = nibble < 10 ? "0" + nibble : "A" + nibble - 10;
        end
    endfunction

    task send_frame;
        input [391:0] text;
        input corrupt_checksum;
        begin
            checksum = 0;
            send_byte("@");
            for (i = 48; i >= 0; i = i - 1) begin
                ch = text[i*8 +: 8];
                checksum = checksum ^ ch;
                send_byte(ch);
            end
            send_byte(hex_ascii(checksum[7:4]));
            send_byte(corrupt_checksum ? "Z" : hex_ascii(checksum[3:0]));
            send_byte("#");
        end
    endtask

    task check_scan;
        input [63:0] expected;
        reg [7:0] seen;
        reg [7:0] segment;
        begin
            seen = 0;
            repeat (9) begin
                @(posedge dut.clkout_1kHZ);
                #10;
                case (seg_cs)
                    8'h01: segment = expected[63:56];
                    8'h02: segment = expected[55:48];
                    8'h04: segment = expected[47:40];
                    8'h08: segment = expected[39:32];
                    8'h10: segment = expected[31:24];
                    8'h20: segment = expected[23:16];
                    8'h40: segment = expected[15:8];
                    8'h80: segment = expected[7:0];
                    default: $fatal(1, "Invalid digit select");
                endcase
                if (seg0 !== segment || seg1 !== segment)
                    $fatal(1, "select=%h expected=%h got=%h/%h", seg_cs, segment, seg0, seg1);
                seen = seen | seg_cs;
            end
            if (seen !== 8'hff) $fatal(1, "Missing digit");
        end
    endtask

    task press_down;
        begin
            buttons[1] = 1;
            #12000000;
            buttons[1] = 0;
            #12000000;
        end
    endtask
    task press_up;
        begin
            buttons[4] = 1;
            #12000000;
            buttons[4] = 0;
            #12000000;
        end
    endtask

    initial begin
        #100;
        rst_n = 1;
        #1000;
        send_byte(8'h04);
        if (dut.mode !== dut.CPU_MONITOR || dut.cpu_selected !== 0 || dut.cpu_valid !== 0)
            $fatal(1, "CPU mode did not enter with first row invalid");
        check_scan(64'h06_00_00_00_00_79_5c_50);

        payload = {"0000033","0000168","0000440","0000266","0004694","0138889","2003704"};
        send_frame(payload, 0);
        if (dut.cpu_valid !== 7'h7f || dut.cpu_values !==
            {28'h0000033,28'h0000168,28'h0000440,28'h0000266,28'h0004694,28'h0138889,28'h2003704})
            $fatal(1, "Valid frame decoded incorrectly: valid=%h values=%h state=%d count=%d checksum=%h sent=%h",
                dut.cpu_valid, dut.cpu_values, dut.u_cpu_monitor.state, dut.u_cpu_monitor.count,
                dut.u_cpu_monitor.checksum, checksum);
        check_scan(64'h06_3f_3f_3f_3f_3f_cf_4f);
        @(negedge clk); dut.u_cpu_monitor.selected = 2;
        check_scan(64'h4f_3f_3f_3f_3f_66_e6_3f);
        @(negedge clk); dut.u_cpu_monitor.selected = 3;
        check_scan(64'h66_3f_3f_3f_3f_5b_7d_7d);
        @(negedge clk); dut.u_cpu_monitor.selected = 4;
        check_scan(64'h6d_3f_3f_3f_66_7d_6f_66);
        @(negedge clk); dut.u_cpu_monitor.selected = 5;
        check_scan(64'h7d_3f_06_4f_7f_7f_7f_6f);
        @(negedge clk); dut.u_cpu_monitor.selected = 0;
        press_down();
        if (dut.cpu_selected !== 1) $fatal(1, "Down button did not select speed exactly once");
        check_scan(64'h5b_3f_3f_3f_3f_86_7d_7f);
        press_up();
        press_up();
        if (dut.cpu_selected !== 6) $fatal(1, "Up wrap did not select uptime");
        check_scan(64'h07_db_3f_bf_4f_87_3f_66);
        press_down();
        if (dut.cpu_selected !== 0) $fatal(1, "Down wrap did not select first row");

        payload = {"-------","0000168","0000440","0000266","0004694","0138889","2003704"};
        send_frame(payload, 0);
        if (dut.cpu_valid !== 7'b0111111) $fatal(1, "Missing field not detected");
        check_scan(64'h06_00_00_00_00_79_5c_50);
        send_frame(payload, 1);
        if (dut.cpu_valid !== 0) $fatal(1, "Bad checksum was not rejected");
        send_frame({"0000033","0000168","0000440","0000266","0004694","0138889","2003704"}, 0);
        send_byte("@");
        send_byte("1");
        if (dut.cpu_valid !== 7'h7f) $fatal(1, "Partial frame changed committed data");
        @(negedge clk); dut.u_cpu_monitor.timeout_count = 4999999;
        @(posedge clk); #1;
        if (dut.cpu_valid !== 0 || dut.u_cpu_monitor.state !== 0)
            $fatal(1, "Partial frame timeout did not invalidate data");
        send_frame({"0000033","0000168","0000440","0000266","0004694","0138889","2003704"}, 0);
        @(negedge clk); dut.u_cpu_monitor.stale_count = 999999999;
        @(posedge clk); #1;
        if (dut.cpu_valid !== 0) $fatal(1, "Stale data was not invalidated");
        send_frame({"0000033","0000168","0000440","0000266","0004694","0138889","2003704"}, 0);
        send_byte("@");
        send_byte("1");
        send_byte(8'hf0);
        if (dut.mode !== dut.IDLE || dut.cpu_valid !== 0) $fatal(1, "Return did not cancel partial CPU frame");
        send_byte(8'h04);
        if (dut.mode !== dut.CPU_MONITOR || dut.cpu_selected !== 0 || dut.cpu_valid !== 0)
            $fatal(1, "CPU reentry did not reset selection and data");
        send_byte(8'h00);
        if (dut.mode !== dut.IDLE) $fatal(1, "Disconnect did not interrupt CPU mode");
        $display("PASS: CPU UART frame, seven metrics, Eor, display, real buttons, wrap, checksum and return");
        $finish;
    end
endmodule
