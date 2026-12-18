`timescale 1ns / 1ps
module game2_integration_tb;
    reg clk = 0, rst_n = 0, rxd = 1;
    reg [4:0] buttons = 0;
    wire [3:0] r, g, b;
    uart_demo dut(.clk(clk), .rst_n(rst_n), .PC_Uart_rxd(rxd),
        .dip_pin(8'hff), .btn_pin(buttons),
        .vga_R_Data_pin(r), .vga_G_Data_pin(g), .vga_B_Data_pin(b));
    defparam dut.u_down_button.DEBOUNCE_CYCLES = 8;
    defparam dut.u_up_button.DEBOUNCE_CYCLES = 8;
    defparam dut.u_left_button.DEBOUNCE_CYCLES = 8;
    defparam dut.u_right_button.DEBOUNCE_CYCLES = 8;
    defparam dut.u_rotate_button.DEBOUNCE_CYCLES = 8;
    always #5 clk = ~clk;
    task send_byte;
        input [7:0] data;
        integer i;
        begin
            rxd = 0; #26042;
            for (i = 0; i < 8; i = i + 1) begin rxd = data[i]; #26042; end
            rxd = 1; #26042;
        end
    endtask
    task button;
        input integer n;
        begin
            @(negedge clk); buttons[n] = 1;
            repeat (20) @(negedge clk);
            buttons[n] = 0;
            repeat (20) @(negedge clk);
        end
    endtask
    task check_pixel;
        input [9:0] screen_x, screen_y;
        input [11:0] color;
        begin
            @(negedge clk);
            force dut.u_vga_standby.x_cnt = screen_x + 144;
            force dut.u_vga_standby.y_cnt = screen_y + 35;
            repeat (12) @(posedge clk);
            #1;
            if ({r,g,b} !== color)
                $fatal(1, "Pixel (%0d,%0d): expected %h got %h", screen_x, screen_y, color, {r,g,b});
            release dut.u_vga_standby.x_cnt;
            release dut.u_vga_standby.y_cnt;
        end
    endtask
    task check_pixel_stream;
        integer sx;
        reg [11:0] expected;
        begin
            @(negedge clk);
            force dut.u_vga_standby.x_cnt = 144 + 128;
            force dut.u_vga_standby.y_cnt = 35 + 35;
            repeat (12) @(negedge clk);
            while (dut.u_vga_standby.pixel_div != 3) @(negedge clk);
            release dut.u_vga_standby.x_cnt;
            for (sx = 128; sx <= 150; sx = sx + 1) begin
                while (dut.u_vga_standby.pixel_div != 3) @(negedge clk);
                expected = sx < 130 ? 12'h000 : 12'h00f;
                @(posedge clk); #1;
                if ({r,g,b} !== expected)
                    $fatal(1, "Streaming VGA alignment at x=%0d expected %h got %h", sx, expected, {r,g,b});
                @(negedge clk);
            end
            release dut.u_vga_standby.y_cnt;
        end
    endtask
    task check_hud;
        input [231:0] expected;
        integer i;
        reg [7:0] expected_char;
        begin
            for (i = 0; i < 29; i = i + 1) begin
                expected_char = expected[231 - i * 8 -: 8];
                @(negedge clk);
                force dut.u_vga_standby.x_cnt = 144 + 146 + i * 12;
                force dut.u_vga_standby.y_cnt = 35 + 8;
                repeat (12) @(posedge clk);
                #1;
                if (dut.u_game2_display.text_char !== expected_char ||
                    (expected_char != " " && dut.u_game2_display.glyph_bits == 0))
                    $fatal(1, "HUD character %0d: expected %c got %c",
                           i, expected_char, dut.u_game2_display.text_char);
                release dut.u_vga_standby.x_cnt;
                release dut.u_vga_standby.y_cnt;
            end
        end
    endtask
    task check_hud_stream;
        integer sx;
        reg [11:0] expected;
        begin
            @(negedge clk);
            force dut.u_vga_standby.x_cnt = 144 + 140;
            force dut.u_vga_standby.y_cnt = 35 + 8;
            repeat (12) @(negedge clk);
            while (dut.u_vga_standby.pixel_div != 3) @(negedge clk);
            release dut.u_vga_standby.x_cnt;
            for (sx = 140; sx <= 180; sx = sx + 1) begin
                while (dut.u_vga_standby.pixel_div != 3) @(negedge clk);
                expected = ((sx >= 146 && sx < 148) ||
                            (sx >= 158 && sx < 168) ||
                            (sx >= 170 && sx < 180)) ? 12'hfff : 12'h000;
                @(posedge clk); #1;
                if ({r,g,b} !== expected)
                    $fatal(1, "Streaming HUD alignment at x=%0d expected %h got %h", sx, expected, {r,g,b});
                @(negedge clk);
            end
            release dut.u_vga_standby.y_cnt;
        end
    endtask
    task check_heart_stream;
        integer sx;
        reg [11:0] expected;
        begin
            @(negedge clk);
            force dut.u_vga_standby.x_cnt = 144 + 546;
            force dut.u_vga_standby.y_cnt = 35 + 54;
            repeat (12) @(negedge clk);
            while (dut.u_vga_standby.pixel_div != 3) @(negedge clk);
            release dut.u_vga_standby.x_cnt;
            for (sx = 546; sx <= 573; sx = sx + 1) begin
                while (dut.u_vga_standby.pixel_div != 3) @(negedge clk);
                expected = sx >= 550 && sx < 570 ? 12'hf33 : 12'h000;
                @(posedge clk); #1;
                if ({r,g,b} !== expected)
                    $fatal(1, "Streaming heart alignment at x=%0d expected %h got %h", sx, expected, {r,g,b});
                @(negedge clk);
            end
            release dut.u_vga_standby.y_cnt;
        end
    endtask
    initial begin
        #100; rst_n = 1; #1000;
        send_byte(8'h07);
        if (dut.mode !== dut.GAME2 || !dut.game2_map_ready || dut.game2_started)
            $fatal(1, "Game2 did not enter ready state");
        check_hud({"LEFT 151  POWER ", "NONE      ", " 0S"});
        check_pixel(146, 8, 12'hfff);
        check_pixel(154, 8, 12'h000);
        check_hud_stream();
        force dut.u_game2.eaten = 51;
        check_hud({"LEFT 100  POWER ", "NONE      ", " 0S"});
        force dut.u_game2.eaten = 52;
        check_hud({"LEFT 099  POWER ", "NONE      ", " 0S"});
        force dut.u_game2.eaten = 141;
        check_hud({"LEFT 010  POWER ", "NONE      ", " 0S"});
        force dut.u_game2.eaten = 142;
        check_hud({"LEFT 009  POWER ", "NONE      ", " 0S"});
        force dut.u_game2.eaten = 151;
        check_hud({"LEFT 000  POWER ", "NONE      ", " 0S"});
        release dut.u_game2.eaten;
        @(negedge clk); dut.u_game2.eaten = 0;
        force dut.u_game2.power = 1;
        force dut.u_game2.effect_count = 0;
        check_hud({"LEFT 151  POWER ", "GHOST     ", " 5S"});
        force dut.u_game2.power = 2;
        force dut.u_game2.effect_count = 100000000;
        check_hud({"LEFT 151  POWER ", "INVINCIBLE", " 4S"});
        force dut.u_game2.power = 3;
        force dut.u_game2.effect_count = 400000000;
        check_hud({"LEFT 151  POWER ", "SLOW      ", " 1S"});
        release dut.u_game2.power;
        release dut.u_game2.effect_count;
        @(negedge clk); dut.u_game2.power = 0; dut.u_game2.effect_count = 0;
        check_pixel(135, 35, 12'h00f);
        check_pixel(178, 58, 12'hfff);
        check_pixel(154, 58, 12'hff0);
        check_pixel(220, 95, 12'h0ff);
        check_pixel(160, 80, 12'h0ff);
        check_pixel(480, 80, 12'hf80);
        check_pixel(220, 300, 12'h0f0);
        check_pixel(550, 50, 12'h000);
        check_pixel(554, 50, 12'hf33);
        check_pixel(558, 66, 12'hf33);
        check_pixel(554, 80, 12'hf33);
        check_pixel(554, 110, 12'hf33);
        check_heart_stream();
        force dut.u_game2.lives = 2;
        check_pixel(554, 80, 12'hf33);
        check_pixel(554, 110, 12'h000);
        force dut.u_game2.lives = 1;
        check_pixel(554, 50, 12'hf33);
        check_pixel(554, 80, 12'h000);
        force dut.u_game2.lives = 0;
        check_pixel(554, 50, 12'h000);
        release dut.u_game2.lives;
        @(negedge clk); dut.u_game2.lives = 3;
        force dut.u_game2.respawn_protected = 1;
        force dut.u_game2_display.blink_count = 0;
        check_pixel(154, 58, 12'h000);
        force dut.u_game2_display.blink_count = 26'h1000000;
        check_pixel(154, 58, 12'hff0);
        release dut.u_game2.respawn_protected;
        @(negedge clk); dut.u_game2.respawn_protected = 0;
        force dut.u_game2.power = 1;
        force dut.u_game2_display.blink_count = 0;
        check_pixel(154, 58, 12'h000);
        force dut.u_game2_display.blink_count = 26'h1000000;
        check_pixel(154, 58, 12'hff0);
        force dut.u_game2.power = 2;
        check_pixel(154, 58, 12'hf80);
        force dut.u_game2.power = 3;
        check_pixel(220, 95, 12'h48f);
        release dut.u_game2.power;
        release dut.u_game2_display.blink_count;
        force dut.u_game2.ghost_alive = 4'b1110;
        check_pixel(220, 95, 12'h000);
        release dut.u_game2.ghost_alive;
        check_pixel(260, 455, 12'hfff);
        check_pixel_stream();
        button(4); if (dut.u_game2.wanted != dut.u_game2.UP) $fatal(1, "U4 is not up");
        button(0); if (dut.u_game2.wanted != dut.u_game2.RIGHT) $fatal(1, "R11 is not right");
        button(1); if (dut.u_game2.wanted != dut.u_game2.DOWN) $fatal(1, "R17 is not down");
        button(3); if (dut.u_game2.wanted != dut.u_game2.LEFT) $fatal(1, "V1 is not left");
        @(negedge clk); dut.u_game2.game_over = 1;
        button(2);
        wait(dut.game2_map_ready);
        if (dut.game2_over || dut.game2_started || dut.game2_eaten != 0)
            $fatal(1, "R15 did not restart after game over");
        send_byte(8'hf0);
        if (dut.mode !== dut.IDLE || dut.game2_started) $fatal(1, "Return failed");
        send_byte(8'h07);
        if (dut.mode !== dut.GAME2 || dut.game2_started || dut.game2_eaten != 0)
            $fatal(1, "Game2 reentry failed");
        send_byte(8'h00);
        if (dut.mode !== dut.IDLE || dut.game2_started) $fatal(1, "Disconnect failed");
        $display("PASS: Game2 UART entry/exit, VGA pixels and mapped buttons");
        $finish;
    end
    initial begin #5000000; $fatal(1, "Game2 integration test timed out"); end
endmodule
