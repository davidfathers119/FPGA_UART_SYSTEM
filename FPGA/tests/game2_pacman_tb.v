`timescale 1ns / 1ps
module game2_pacman_tb;
    reg clk = 0, rst_n = 0, active = 0;
    reg up = 0, down = 0, left = 0, right = 0, restart = 0;
    wire [4:0] x, y;
    wire [7:0] eaten;
    wire started, over, won, ready;
    integer i, pellets;
    game2_pacman #(.STEP_CYCLES(50)) dut(
        .clk(clk), .rst_n(rst_n), .active(active),
        .up_press(up), .down_press(down), .left_press(left), .right_press(right),
        .restart_press(restart), .display_addr(9'd0), .display_tile(),
        .pac_x(x), .pac_y(y), .eaten(eaten), .started(started),
        .game_over(over), .won(won), .map_ready(ready)
    );
    always #5 clk = ~clk;
    task step;
        begin
            wait(dut.state == dut.READY);
            @(negedge clk); dut.step_count = 49;
            @(negedge clk);
            wait(dut.state == dut.READY);
            @(negedge clk);
        end
    endtask
    task reset_game;
        begin
            @(negedge clk); active = 0;
            repeat (2) @(negedge clk);
            active = 1;
            wait(ready);
            @(negedge clk);
        end
    endtask
    initial begin
        #20; @(negedge clk); rst_n = 1; active = 1;
        wait(ready); @(negedge clk);
        pellets = 0;
        for (i = 0; i < 441; i = i + 1)
            if (dut.map[i] == 1 || dut.map[i] == 2 ||
                dut.map[i] == 5 || dut.map[i] == 6 || dut.map[i] == 7) pellets = pellets + 1;
        if (pellets != 151 || x != 2 || y != 1 || started)
            $fatal(1, "Incorrect initialization: %0d pellets", pellets);
        repeat (110) @(negedge clk);
        if (x != 2 || y != 1 || dut.ghost0_y != 3)
            $fatal(1, "Game moved before direction input");
        up = 1; @(negedge clk); up = 0;
        dut.step_count = 48;
        @(posedge clk); #1;
        if (dut.state != dut.READY || dut.step_count != 49)
            $fatal(1, "Movement timer expired early");
        @(posedge clk); #1;
        if (dut.state != dut.PLAYER_READ || dut.step_count != 0)
            $fatal(1, "Movement timer did not expire at the interval");
        wait(dut.state == dut.READY); @(negedge clk);
        if (x != 2 || y != 1 || dut.ghost0_y != 2)
            $fatal(1, "Blocked initial direction or ghost movement failed");
        right = 1; @(negedge clk); right = 0;
        step();
        if (x != 3 || y != 1 || eaten != 1 || dut.map[24] != 0)
            $fatal(1, "Right movement or pellet consumption failed");
        dut.ghost0_x = 7; dut.ghost0_y = 1;
        down = 1; @(negedge clk); down = 0;
        step();
        if (x != 4 || y != 1 || dut.wanted != dut.DOWN || !dut.ghost_reverse[0])
            $fatal(1, "Blocked turn did not retain requested direction");
        step();
        if (x != 5 || y != 1)
            $fatal(1, "Blocked turn did not continue straight");
        step();
        if (x != 5 || y != 2 || dut.direction != dut.DOWN)
            $fatal(1, "Buffered turn did not execute");

        reset_game();
        @(negedge clk);
        dut.lives = 1;
        dut.ghost0_x = 3; dut.ghost0_y = 1;
        right = 1; @(negedge clk); right = 0;
        step();
        if (!over || won) $fatal(1, "Player/ghost collision did not end game");
        restart = 1; @(negedge clk); restart = 0;
        wait(ready); @(negedge clk);
        if (over || won || started || eaten != 0 || dut.map[24] != 2)
            $fatal(1, "Restart did not restore game and pellets");

        @(negedge clk);
        dut.lives = 1;
        dut.ghost0_x = 2; dut.ghost0_y = 2;
        up = 1; @(negedge clk); up = 0;
        step();
        if (!over || won) $fatal(1, "Ghost moving onto player did not end game");
        reset_game();
        @(negedge clk);
        dut.pac_x = 0; dut.pac_y = 9;
        left = 1; @(negedge clk); left = 0;
        step();
        if (x != 20 || y != 9) $fatal(1, "Tunnel wrap failed");
        reset_game();
        @(negedge clk); dut.eaten = 150; right = 1;
        @(negedge clk); right = 0;
        step();
        if (!won || over || eaten != 151)
            $fatal(1, "Last pellet did not produce victory");
        reset_game();
        if (won || started || dut.map[24] != 2)
            $fatal(1, "Mode reentry did not reset the game");
        $display("PASS: Game2 initialization, movement, turns, ghosts, collisions, win and reset");
        $finish;
    end
    initial begin #200000; $fatal(1, "Game2 test timed out"); end
endmodule
