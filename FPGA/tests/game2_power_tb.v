`timescale 1ns / 1ps
module game2_power_tb;
    reg clk = 0, rst_n = 0, active = 0;
    reg up = 0, down = 0, left = 0, right = 0, restart = 0;
    wire [4:0] x, y;
    wire [1:0] power;
    wire [2:0] seconds;
    wire [3:0] alive;
    wire over, ready;
    game2_pacman #(.STEP_CYCLES(100), .EFFECT_CYCLES(200), .RETREAT_CYCLES(2000)) dut(
        .clk(clk), .rst_n(rst_n), .active(active),
        .up_press(up), .down_press(down), .left_press(left), .right_press(right),
        .restart_press(restart), .display_addr(9'd0), .display_tile(),
        .pac_x(x), .pac_y(y), .power(power), .power_seconds(seconds), .ghost_alive(alive),
        .game_over(over), .map_ready(ready)
    );
    always #5 clk = ~clk;
    task reset_game;
        begin
            @(negedge clk); active = 0;
            repeat (2) @(negedge clk);
            active = 1;
            wait(ready);
            @(negedge clk);
        end
    endtask
    task step;
        begin
            wait(dut.state == dut.READY);
            @(negedge clk); dut.step_count = 99;
            @(negedge clk);
            wait(dut.state == dut.READY);
            @(negedge clk);
        end
    endtask
    task move_ai;
        begin
            @(negedge clk);
            dut.ghost_index = 3;
            dut.state = dut.GHOST_READ;
            @(negedge clk);
            wait(dut.state == dut.READY);
            @(negedge clk);
        end
    endtask
    initial begin
        #20; @(negedge clk); rst_n = 1; active = 1;
        wait(ready); @(negedge clk);
        if (dut.map[44] != 5 || dut.map[60] != 6 ||
            dut.map[317] != 5 || dut.map[333] != 6 ||
            dut.map[278] != 7 || dut.map[288] != 7)
            $fatal(1, "Special pellet locations incorrect");
        force dut.power = 1;
        force dut.effect_count = 0; #1;
        if (seconds != 5) $fatal(1, "Countdown did not start at five");
        force dut.effect_count = 39; #1;
        if (seconds != 5) $fatal(1, "Countdown changed before first boundary");
        force dut.effect_count = 40; #1;
        if (seconds != 4) $fatal(1, "Countdown did not change to four");
        force dut.effect_count = 80; #1;
        if (seconds != 3) $fatal(1, "Countdown did not change to three");
        force dut.effect_count = 120; #1;
        if (seconds != 2) $fatal(1, "Countdown did not change to two");
        force dut.effect_count = 160; #1;
        if (seconds != 1) $fatal(1, "Countdown did not change to one");
        force dut.effect_count = 199; #1;
        if (seconds != 1) $fatal(1, "Countdown changed before effect expired");
        force dut.power = 0; #1;
        if (seconds != 0) $fatal(1, "Countdown did not clear without power");
        release dut.power;
        release dut.effect_count;
        @(negedge clk); dut.power = 0; dut.effect_count = 0;

        dut.ghost_alive = 0;
        dut.map[24] = 5;
        dut.map[25] = 6;
        right = 1; @(negedge clk); right = 0;
        step();
        if (power != 1 || dut.eaten != 1 || dut.map[24] != 0)
            $fatal(1, "Ghost pellet was not consumed");
        step();
        if (power != 2 || dut.eaten != 2 || dut.map[25] != 0 ||
            dut.effect_count >= 40)
            $fatal(1, "Invincibility did not replace and restart ghost power");
        @(negedge clk); dut.effect_count = 0;
        repeat (199) @(negedge clk);
        if (power != 2) $fatal(1, "Power expired before its full interval");
        @(negedge clk);
        if (power != 0) $fatal(1, "Power did not expire");

        reset_game();
        dut.ghost_alive = 1;
        dut.ghost0_x = 3; dut.ghost0_y = 1;
        dut.map[24] = 5;
        right = 1; @(negedge clk); right = 0;
        step();
        if (over || power != 1 || !alive[0] || x != 3)
            $fatal(1, "Ghost pellet did not protect against collision");
        @(negedge clk); dut.ghost0_x = x; dut.ghost0_y = y; dut.effect_count = 199;
        repeat (3) @(negedge clk);
        if (over || dut.lives != 2)
            $fatal(1, "Overlapping ghost did not cost a life after expiry");

        reset_game();
        dut.ghost_alive = 1;
        dut.ghost0_x = 3; dut.ghost0_y = 1;
        dut.map[24] = 6;
        right = 1; @(negedge clk); right = 0;
        step();
        if (over || power != 2 || alive[0] || x != 3)
            $fatal(1, "Invincibility did not eliminate ghost on player movement");
        reset_game();
        dut.ghost_alive = 1;
        dut.ghost0_x = 2; dut.ghost0_y = 2;
        dut.power = 2; dut.effect_count = 0;
        up = 1; @(negedge clk); up = 0;
        step();
        if (over || alive[0])
            $fatal(1, "Invincibility did not eliminate ghost on ghost movement");

        reset_game();
        dut.ghost_alive = 4'b1000;
        dut.ghost3_x = 3; dut.ghost3_y = 1;
        dut.ai_last_dir = dut.LEFT;
        dut.trail2_x = 2; dut.trail2_y = 1;
        dut.power = 2; dut.started = 1;
        move_ai();
        if (over || alive[3])
            $fatal(1, "Invincibility did not eliminate the tracking ghost");

        reset_game();
        dut.ghost_alive = 0;
        right = 1; @(negedge clk); right = 0;
        step(); step();
        if (x != 4 || dut.trail2_x != 2 || dut.trail2_y != 1)
            $fatal(1, "Trail did not retain position from two player moves ago");
        dut.ghost_alive = 4'b1000;
        dut.ghost3_x = 6; dut.ghost3_y = 1; dut.ai_last_dir = dut.LEFT;
        move_ai();
        if (dut.ghost3_x != 5 || dut.ghost3_y != 1)
            $fatal(1, "Tracking ghost did not move toward two-move-old position");

        @(negedge clk);
        dut.ghost3_x = 10; dut.ghost3_y = 19; dut.ai_last_dir = dut.RIGHT;
        dut.retreat_count = 1999;
        @(negedge clk);
        if (dut.retreat_moves != 3) $fatal(1, "Retreat timer did not start three actions");
        move_ai(); move_ai(); move_ai();
        if (dut.ghost3_x != 13 || dut.ghost3_y != 19 || dut.retreat_moves != 0)
            $fatal(1, "Retreat did not move three actions toward spawn");
        reset_game();
        if (alive != 4'b1111 || power != 0 || dut.retreat_moves != 0 ||
            dut.trail2_x != 2 || dut.trail2_y != 1)
            $fatal(1, "Reset did not restore powers, ghosts and trail");

        dut.ghost_alive = 4'b1001;
        dut.map[24] = 7;
        right = 1; @(negedge clk); right = 0;
        step();
        if (power != 3 || dut.map[24] != 0 || dut.eaten != 1 ||
            dut.ghost0_y != 3 || dut.ghost3_x != 13 || dut.ghost3_y != 19)
            $fatal(1, "Slow pellet did not start or ghosts moved too soon");
        step();
        step();
        if (dut.ghost0_y != 3 || dut.ghost3_x != 13 || dut.ghost3_y != 19)
            $fatal(1, "Ghosts moved within first three slowed opportunities");
        step();
        if (dut.ghost0_y != 2 || (dut.ghost3_x == 13 && dut.ghost3_y == 19))
            $fatal(1, "Both ghost types must move on fourth slowed opportunity");
        @(negedge clk);
        dut.effect_count = 0;
        force dut.step_count = 0;
        repeat (199) @(negedge clk);
        if (power != 3) $fatal(1, "Slow effect expired before its full interval");
        @(negedge clk);
        if (power != 0) $fatal(1, "Slow effect did not expire");
        release dut.step_count;
        step();
        if (dut.ghost0_y != 1)
            $fatal(1, "Ghost did not resume normal speed after slow expired");

        reset_game();
        dut.ghost_alive = 0;
        dut.power = 2;
        dut.map[24] = 7;
        dut.map[25] = 5;
        right = 1; @(negedge clk); right = 0;
        step();
        if (power != 3 || dut.effect_count >= 40)
            $fatal(1, "Slow did not replace invincibility");
        step();
        if (power != 1 || dut.effect_count >= 40)
            $fatal(1, "Ghost pellet did not replace slow");

        reset_game();
        dut.ghost_alive = 1;
        dut.ghost0_x = 3; dut.ghost0_y = 1;
        dut.power = 2;
        dut.map[24] = 7;
        right = 1; @(negedge clk); right = 0;
        step();
        if (over || dut.lives != 2 || !alive[0])
            $fatal(1, "Slow pellet must not protect against a player collision");
        reset_game();
        dut.ghost_alive = 1;
        dut.ghost0_x = 2; dut.ghost0_y = 2;
        dut.power = 3; dut.slow_phase = 3;
        up = 1; @(negedge clk); up = 0;
        step();
        if (over || dut.lives != 2) $fatal(1, "Slow must not protect against a ghost collision");
        reset_game();
        if (power != 0 || dut.slow_phase != 0 || dut.map[278] != 7 || dut.map[288] != 7)
            $fatal(1, "Reset did not restore slow pellets and movement phase");

        $display("PASS: powers, slow speed, replacement, expiry, collisions, trail, retreat and reset");
        $finish;
    end
    initial begin #200000; $fatal(1, "Game2 power test timed out"); end
endmodule
