`timescale 1ns / 1ps
module game2_lives_tb;
    reg clk = 0, rst_n = 0, active = 0;
    reg up = 0, right = 0, restart = 0;
    wire [4:0] x, y;
    wire [7:0] eaten;
    wire [1:0] lives;
    wire protected_spawn, started, over, won, ready;
    game2_pacman #(.STEP_CYCLES(60), .EFFECT_CYCLES(500),
                   .RETREAT_CYCLES(2000), .RESPAWN_CYCLES(160)) dut(
        .clk(clk), .rst_n(rst_n), .active(active),
        .up_press(up), .down_press(1'b0), .left_press(1'b0), .right_press(right),
        .restart_press(restart), .display_addr(9'd0), .display_tile(),
        .pac_x(x), .pac_y(y), .eaten(eaten), .lives(lives),
        .respawn_protected(protected_spawn), .started(started),
        .game_over(over), .won(won), .map_ready(ready)
    );
    always #5 clk = ~clk;
    task step;
        begin
            wait(dut.state == dut.READY);
            @(negedge clk); dut.step_count = 59;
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
        if (lives != 3 || protected_spawn || started)
            $fatal(1, "Game must start with three lives and no protection");

        dut.ghost_alive = 1;
        right = 1; @(negedge clk); right = 0;
        step();
        if (x != 3 || eaten != 1 || dut.map[24] != 0)
            $fatal(1, "Setup: player did not consume first pellet");
        dut.ghost0_x = 4; dut.ghost0_y = 1;
        dut.power = dut.POWER_SLOW;
        step();
        if (lives != 2 || over || started || !protected_spawn || x != 2 || y != 1 ||
            dut.power != 0 || eaten != 1 || dut.map[24] != 0 || dut.map[25] != 2 ||
            dut.ghost_alive != 1 || dut.ghost0_x != 4)
            $fatal(1, "Player collision did not respawn while preserving progress");
        repeat (180) @(negedge clk);
        if (!protected_spawn || dut.respawn_count != 0 || lives != 2 || started)
            $fatal(1, "Protection elapsed while waiting for input");

        dut.ghost0_x = 3; dut.ghost0_y = 1;
        right = 1; @(negedge clk); right = 0;
        step();
        if (lives != 2 || over || x != 3 || !protected_spawn)
            $fatal(1, "Protected player collided while moving into a ghost");
        @(negedge clk);
        dut.ghost0_x = 10; dut.ghost0_y = 1;
        dut.respawn_count = 0;
        force dut.step_count = 0;
        repeat (159) @(negedge clk);
        if (!protected_spawn) $fatal(1, "Protection expired too soon");
        @(negedge clk);
        if (protected_spawn) $fatal(1, "Protection exceeded its interval");
        release dut.step_count;

        dut.ghost0_x = 4; dut.ghost0_y = 2; dut.ghost_reverse[0] = 0;
        up = 1; @(negedge clk); up = 0;
        step();
        if (lives != 1 || over || started || !protected_spawn || x != 2 || y != 1)
            $fatal(1, "Ghost moving onto player did not cost second life");
        dut.respawn_protected = 0;
        dut.ghost0_x = 3; dut.ghost0_y = 1;
        right = 1; @(negedge clk); right = 0;
        step();
        if (lives != 0 || !over || started || x != 2 || y != 1)
            $fatal(1, "Final life did not end game");
        restart = 1; @(negedge clk); restart = 0;
        wait(ready); @(negedge clk);
        if (lives != 3 || over || protected_spawn || eaten != 0 || dut.map[24] != 2)
            $fatal(1, "Restart did not restore lives and map");

        dut.ghost_alive = 4'b1000;
        dut.ghost3_x = 3; dut.ghost3_y = 1;
        dut.ai_last_dir = dut.LEFT;
        dut.trail2_x = 2; dut.trail2_y = 1;
        dut.started = 1;
        dut.ghost_index = 3;
        dut.state = dut.GHOST_READ;
        @(negedge clk);
        wait(dut.state == dut.READY); @(negedge clk);
        if (lives != 2 || over || !protected_spawn)
            $fatal(1, "Tracking ghost collision did not cost a life");
        dut.ghost_alive = 1;
        dut.ghost0_x = 2; dut.ghost0_y = 2; dut.ghost_reverse[0] = 0;
        up = 1; @(negedge clk); up = 0;
        step();
        if (lives != 2 || over || dut.ghost0_x != 2 || dut.ghost0_y != 1)
            $fatal(1, "Protected player collided when ghost moved onto player");
        @(negedge clk);
        force dut.step_count = 0;
        dut.respawn_count = 159;
        @(negedge clk);
        if (protected_spawn || lives != 2)
            $fatal(1, "Protection did not expire while overlapping");
        @(negedge clk);
        if (lives != 1 || !protected_spawn || started)
            $fatal(1, "Overlapping ghost did not cost a life after protection expired");
        release dut.step_count;

        reset_game();
        dut.ghost_alive = 1;
        dut.eaten = 150;
        dut.ghost0_x = 3; dut.ghost0_y = 1;
        right = 1; @(negedge clk); right = 0;
        step();
        if (lives != 2 || won || eaten != 150 || dut.map[24] != 2)
            $fatal(1, "Fatal collision consumed the last pellet");
        dut.ghost0_x = 10; dut.ghost0_y = 1;
        right = 1; @(negedge clk); right = 0;
        step();
        if (!won || eaten != 151 || lives != 2)
            $fatal(1, "Last pellet could not be collected after respawn");
        $display("PASS: lives, respawn, protection, collision paths, map and restart");
        $finish;
    end
    initial begin #200000; $fatal(1, "Game2 lives test timed out"); end
endmodule
