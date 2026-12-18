`timescale 1ns / 1ps
module game1_integration_tb;
    reg clk = 0, rst_n = 0, rxd = 1;
    reg [4:0] buttons = 0;
    integer i;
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
            if ({r,g,b} !== color) $fatal(1, "VGA pixel (%0d,%0d): expected %h got %h", screen_x, screen_y, color, {r,g,b});
            release dut.u_vga_standby.x_cnt;
            release dut.u_vga_standby.y_cnt;
        end
    endtask
    initial begin
        #100; rst_n = 1; #1000;
        check_pixel(300, 75, 12'h000);
        send_byte(8'h06);
        if (dut.mode !== dut.GAME1 || dut.game_running || dut.game_board !== 0)
            $fatal(1, "Game must enter paused");
        force dut.game_next_type = 3'd1;
        check_pixel(141, 124, 12'h000);
        check_pixel(141, 125, 12'h000);
        check_pixel(141, 144, 12'h000);
        check_pixel(141, 145, 12'hf80);
        check_pixel(141, 164, 12'hf80);
        check_pixel(141, 165, 12'hf80);
        check_pixel(141, 184, 12'hf80);
        check_pixel(141, 185, 12'h000);
        check_pixel(141, 204, 12'h000);
        check_pixel(141, 205, 12'h000);
        release dut.game_next_type;
        check_pixel(300, 75, 12'hfff);
        check_pixel(391, 105, 12'hff0);
        check_pixel(390, 105, 12'h000);
        check_pixel(331, 81, 12'h333);
        for (i = 0; i < 10; i = i + 1) begin
            check_pixel(310 + i * 20, 81, 12'h000);
            check_pixel(311 + i * 20, 81, 12'h333);
        end
        for (i = 0; i < 14; i = i + 1) begin
            check_pixel(331, 80 + i * 20, 12'h000);
            check_pixel(331, 81 + i * 20, 12'h333);
        end
        button(4);
        if (!dut.game_running) $fatal(1, "U4 did not start game");
        button(0);
        if (dut.game_piece_x !== 4) $fatal(1, "R11 did not move right");
        button(3);
        if (dut.game_piece_x !== 3) $fatal(1, "V1 did not move left");
        button(2);
        if (dut.game_piece !== 16'h0262) $fatal(1, "R15 did not rotate");
        button(1);
        repeat (120) @(posedge clk);
        #1;
        if (dut.game_board === 0 || dut.game_piece !== 16'h0660)
            $fatal(1, "R17 did not hard drop and spawn");
        @(negedge clk);
        dut.u_game1.board[139:130] = 10'h3ff;
        dut.u_game1.state = dut.u_game1.CHECK_ROWS;
        repeat (3) @(negedge clk);
        if (dut.u_game1.state !== dut.u_game1.FLASH) $fatal(1, "Flash did not start");
        check_pixel(311, 341, 12'h0ff);
        @(negedge clk); dut.u_game1.flash_count = 24999998;
        @(posedge clk); #1;
        if (dut.u_game1.flash_count !== 24999999 || dut.game_hidden_rows !== 0)
            $fatal(1, "Flash changed before 0.25 seconds");
        @(posedge clk); #1;
        if (dut.u_game1.flash_count !== 0 || dut.game_hidden_rows !== 14'h2000)
            $fatal(1, "Flash did not change at 0.25 seconds");
        check_pixel(311, 341, 12'h333);
        check_pixel(330, 341, 12'h000);
        send_byte(8'hf0);
        if (dut.mode !== dut.IDLE || dut.game_board !== 0) $fatal(1, "Return did not exit and reset game");
        check_pixel(300, 75, 12'h000);
        send_byte(8'h06);
        if (dut.mode !== dut.GAME1 || dut.game_running || dut.game_board !== 0)
            $fatal(1, "Game reentry did not reset");
        button(4);
        @(negedge clk);
        dut.u_game1.board[139:130] = 10'h3ff;
        dut.u_game1.state = dut.u_game1.CHECK_ROWS;
        repeat (3) @(negedge clk);
        if (dut.u_game1.state !== dut.u_game1.FLASH) $fatal(1, "Flash did not restart");
        send_byte(8'h00);
        if (dut.mode !== dut.IDLE || dut.game_board !== 0) $fatal(1, "Disconnect did not exit game");
        $display("PASS: VGA grid and flashing, mapped buttons, return and disconnect during flash");
        $finish;
    end
endmodule
