`timescale 1ns / 1ps
module vga_standby_tb;
    reg clk = 0;
    reg rst_n = 0;
    reg spectrum_active = 0;
    reg [255:0] spectrum_heights = 0;
    reg [767:0] waveform_samples = 0;
    wire hs, vs;
    wire [3:0] r, g, b;
    integer x, y, hold_cycle;
    integer dx, dy;
    reg expected_disc;
    integer hs_low = 0, vs_low = 0, lit_pixels = 0;
    reg [13:0] saved_output;
    vga_standby dut(.clk(clk), .rst_n(rst_n),
        .game_active(1'b0), .game_pixel(12'd0),
        .spectrum_active(spectrum_active), .spectrum_heights(spectrum_heights),
        .waveform_samples(waveform_samples),
        .hsync(hs), .vsync(vs), .R(r), .G(g), .B(b));
    always #5 clk = ~clk;

    task sample_pixel;
        input [9:0] screen_x, screen_y;
        input [11:0] expected_rgb;
        begin
            @(negedge clk);
            dut.x_cnt = screen_x + 10'd144;
            dut.y_cnt = screen_y + 10'd35;
            dut.pixel_div = 3;
            @(posedge clk);
            #1;
            if ({r, g, b} !== expected_rgb)
                $fatal(1, "Pixel (%0d,%0d): expected %h, got %h",
                    screen_x, screen_y, expected_rgb, {r, g, b});
        end
    endtask

    task next_frame;
        begin
            @(negedge clk);
            dut.x_cnt = 799;
            dut.y_cnt = 524;
            dut.pixel_div = 3;
            @(posedge clk);
            #1;
            if (dut.x_cnt !== 0 || dut.y_cnt !== 0)
                $fatal(1, "Frame counters did not wrap");
        end
    endtask

    initial begin
        #20;
        @(negedge clk);
        rst_n = 1;
        for (y = 0; y < 525; y = y + 1) begin
            for (x = 0; x < 800; x = x + 1) begin
                repeat (4) @(posedge clk);
                #1;
                if (hs !== (x >= 96) || vs !== (y >= 2))
                    $fatal(1, "Sync misalignment at (%0d,%0d)", x, y);
                if (!hs) hs_low = hs_low + 1;
                if (!vs) vs_low = vs_low + 1;
                if ({r, g, b} !== 12'h000) begin
                    if ({r, g, b} !== 12'h0ff ||
                        x < 564 || x >= 666 || y < 135 || y >= 199)
                        $fatal(1, "Unexpected image or color outside DVD bounds");
                    lit_pixels = lit_pixels + 1;
                end
            end
        end
        if (hs_low != 96 * 525 || vs_low != 2 * 800 || lit_pixels < 1000)
            $fatal(1, "Incorrect sync widths or missing DVD pixels");
        if (dut.dvd_left !== 416 || dut.dvd_top !== 107)
            $fatal(1, "DVD did not move exactly once per frame");
        saved_output = {hs, vs, r, g, b};
        for (hold_cycle = 0; hold_cycle < 3; hold_cycle = hold_cycle + 1) begin
            @(posedge clk);
            #1;
            if ({hs, vs, r, g, b} !== saved_output)
                $fatal(1, "Output changed between pixel enables");
        end

        @(negedge clk);
        rst_n = 0;
        #1;
        if ({hs, vs, r, g, b} !== 0)
            $fatal(1, "Reset did not blank VGA");
        @(negedge clk);
        rst_n = 1;
        sample_pixel(420, 100, 12'h0ff);
        sample_pixel(426, 106, 12'h000);
        sample_pixel(516, 155, 12'h0ff);
        sample_pixel(471, 155, 12'h000);
        sample_pixel(80, 60, 12'h000);
        for (y = 0; y < 64; y = y + 1) begin
            for (x = 0; x < 102; x = x + 1) begin
                @(negedge clk);
                dut.x_cnt = 564 + x;
                dut.y_cnt = 135 + y;
                #1;
                dx = x - 51;
                dy = y - 55;
                expected_disc = y >= 49 && y <= 61 &&
                    dx*dx + 64*dy*dy >= 1600 && dx*dx + 64*dy*dy <= 2304;
                if (dut.dvd_disc !== expected_disc)
                    $fatal(1, "Ring differs from original at (%0d,%0d)", x, y);
            end
        end
        next_frame();
        if (dut.dvd_left !== 416 || dut.dvd_top !== 107)
            $fatal(1, "Pixel sampling moved the image during a frame");

        @(negedge clk);
        dut.dvd_left = 537;
        dut.dvd_top = 414;
        dut.dvd_right = 1;
        dut.dvd_down = 1;
        next_frame();
        if (dut.dvd_left !== 538 || dut.dvd_top !== 416 ||
            dut.dvd_right !== 0 || dut.dvd_down !== 0 || dut.dvd_color !== 1)
            $fatal(1, "Bottom/right corner did not clamp, reverse and change color once");
        sample_pixel(538, 416, 12'hf80);
        next_frame();
        if (dut.dvd_left !== 534 || dut.dvd_top !== 409)
            $fatal(1, "DVD did not travel away from bottom/right edges");
        @(negedge clk);
        dut.dvd_left = 2;
        dut.dvd_top = 3;
        dut.dvd_color = 5;
        next_frame();
        if (dut.dvd_left !== 0 || dut.dvd_top !== 0 ||
            dut.dvd_right !== 1 || dut.dvd_down !== 1 || dut.dvd_color !== 0)
            $fatal(1, "Top/left corner bounce or color wrap failed");
        next_frame();
        if (dut.dvd_left !== 4 || dut.dvd_top !== 7)
            $fatal(1, "DVD did not travel away from top/left edges");
        spectrum_active = 1;
        waveform_samples = {64{12'd2048}};
        spectrum_heights[7:0] = 8'd10;
        sample_pixel(72, 8, 12'hfff);
        sample_pixel(72, 212, 12'hfff);
        sample_pixel(4, 221, 12'hfff);
        sample_pixel(12, 221, 12'hfff);
        sample_pixel(548, 438, 12'hfff);
        sample_pixel(330, 112, 12'h0ff);
        sample_pixel(87, 410, 12'h0f0);
        sample_pixel(94, 410, 12'h000);
        sample_pixel(100, 416, 12'h888);
        sample_pixel(72, 176, 12'h888);
        sample_pixel(420, 100, 12'h000);
        $display("PASS: VGA timing, DVD standby and labeled time/frequency plots");
        $finish;
    end
    initial begin
        #20000000;
        $fatal(1, "VGA test timeout");
    end
endmodule
