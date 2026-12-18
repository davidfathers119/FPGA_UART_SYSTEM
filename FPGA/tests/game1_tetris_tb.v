`timescale 1ns / 1ps
module game1_tetris_tb;
    reg clk = 0, rst_n = 0, active = 0;
    reg start = 0, left = 0, right = 0, rotate = 0, drop = 0;
    wire [139:0] board;
    wire [15:0] piece;
    wire signed [5:0] x;
    wire [3:0] y;
    wire [2:0] next_type;
    wire [9:0] score;
    wire running, over;
    wire [13:0] hidden_rows;
    wire piece_visible;
    integer n, blocks;
    game1_tetris #(.FALL_CYCLES(1000), .FLASH_HALF_CYCLES(4)) dut(
        .clk(clk), .rst_n(rst_n), .active(active),
        .start_press(start), .left_press(left), .right_press(right),
        .rotate_press(rotate), .drop_press(drop),
        .board(board), .piece(piece), .piece_x(x), .piece_y(y),
        .next_type(next_type), .score(score), .running(running), .game_over(over),
        .hidden_rows(hidden_rows), .piece_visible(piece_visible)
    );
    always #5 clk = ~clk;
    task press_start;
        begin @(negedge clk); start = 1; @(negedge clk); start = 0; end
    endtask
    task press_left;
        begin @(negedge clk); left = 1; @(negedge clk); left = 0; end
    endtask
    task press_right;
        begin @(negedge clk); right = 1; @(negedge clk); right = 0; end
    endtask
    task press_rotate;
        begin @(negedge clk); rotate = 1; @(negedge clk); rotate = 0; end
    endtask
    task press_drop;
        begin @(negedge clk); drop = 1; @(negedge clk); drop = 0; end
    endtask
    task check_flash;
        input [13:0] rows;
        input [139:0] expected_board;
        input [9:0] expected_score;
        integer phase;
        begin
            while (dut.state != dut.FLASH) @(negedge clk);
            if (dut.flash_rows !== rows || hidden_rows !== 0 || piece_visible)
                $fatal(1, "Flash did not start with the correct visible rows");
            start = 1;
            @(negedge clk); start = 0;
            repeat (10) @(negedge clk);
            if (running || dut.flash_count !== 0 || dut.flash_phase !== 0 || board !== expected_board)
                $fatal(1, "Pause did not freeze the flash");
            start = 1;
            @(negedge clk); start = 0;
            for (phase = 0; phase < 8; phase = phase + 1) begin
                if (dut.state !== dut.FLASH || dut.flash_phase !== phase ||
                    hidden_rows !== (phase % 2 ? rows : 14'd0) ||
                    board !== expected_board || score !== expected_score)
                    $fatal(1, "Incorrect flash phase %0d, rows=%h", phase, hidden_rows);
                repeat (4) @(negedge clk);
            end
            if (dut.state !== dut.CLEAR || board !== expected_board || hidden_rows !== 0)
                $fatal(1, "Flash did not last exactly eight half-periods");
        end
    endtask
    initial begin
        #20; @(negedge clk); rst_n = 1; active = 1;
        repeat (1100) @(posedge clk);
        if (running !== 0 || y !== 0 || board !== 0) $fatal(1, "Game must start paused");
        press_left();
        if (x !== 3) $fatal(1, "Paused movement changed position");
        press_start();
        if (!running) $fatal(1, "Start failed");
        repeat (3) @(negedge clk);
        left = 1;
        @(negedge clk); left = 0; right = 1;
        @(negedge clk); right = 0;
        repeat (4) @(negedge clk);
        if (x !== 3) $fatal(1, "Movement during collision wait was lost");
        @(negedge clk); dut.fall_count = 999;
        @(posedge clk); #1;
        if (y !== 1 || dut.fall_count !== 0) $fatal(1, "Automatic fall did not occur at interval");
        @(negedge clk); dut.piece_y = 0;
        repeat (10) press_left();
        if (x !== 0) $fatal(1, "Left wall collision failed: %0d", x);
        repeat (12) press_right();
        if (x !== 7) $fatal(1, "Right wall collision failed: %0d", x);
        repeat (4) press_left();
        press_rotate();
        if (piece !== 16'h0262) $fatal(1, "Rotation failed: %h", piece);
        press_start();
        repeat (1100) @(posedge clk);
        if (running || y !== 0) $fatal(1, "Pause did not freeze timer");
        press_start();
        press_drop();
        repeat (120) @(posedge clk);
        #1;
        blocks = 0;
        for (n = 0; n < 140; n = n + 1) blocks = blocks + board[n];
        if (blocks != 4 || dut.state !== dut.PLAY || piece !== 16'h0660 || y !== 0)
            $fatal(1, "Hard drop did not lock and spawn: blocks=%0d state=%0d piece=%h y=%0d", blocks, dut.state, piece, y);

        @(negedge clk);
        dut.board = 0;
        dut.board[139:130] = 10'b1111110000;
        dut.piece = 16'h00f0;
        dut.piece_x = 0;
        dut.piece_y = 12;
        dut.state = dut.PLAY;
        press_drop();
        check_flash(14'h2000, {10'h3ff, 130'd0}, 0);
        repeat (120) @(posedge clk);
        #1;
        if (score !== 1 || board !== 0 || dut.state !== dut.PLAY)
            $fatal(1, "Hard drop did not clear completed line and score");
        @(negedge clk);
        dut.board = 0;
        dut.board[139:130] = 10'b1111111100;
        dut.board[129:120] = 10'b1111111100;
        dut.piece = 16'h0660;
        dut.piece_x = -1;
        dut.piece_y = 11;
        dut.state = dut.PLAY;
        press_drop();
        check_flash(14'h3000, {20'hfffff, 120'd0}, 1);
        repeat (120) @(posedge clk);
        #1;
        if (score !== 3 || board !== 0 || dut.state !== dut.PLAY)
            $fatal(1, "Hard drop did not clear both completed lines: score=%0d board=%h state=%d x=%d y=%d", score, board, dut.state, x, y);
        @(negedge clk);
        dut.board = 0;
        dut.board[14] = 1;
        dut.piece = 16'h0720;
        dut.piece_x = 3;
        dut.piece_y = 0;
        dut.next_type = 1;
        dut.state = dut.PLAY;
        dut.collision_ready = 0;
        repeat (3) @(negedge clk);
        press_drop();
        repeat (120) @(posedge clk);
        #1;
        if (!over || running) $fatal(1, "Blocked spawn did not end game");
        press_start();
        if (over || !running || board !== 0 || score !== 0 || x !== 3 || y !== 0)
            $fatal(1, "Game-over restart failed");
        @(negedge clk); active = 0;
        @(posedge clk); #1;
        if (running || board !== 0 || score !== 0) $fatal(1, "Exit did not reset game");
        $display("PASS: movement, flash timing and pause, simultaneous rows, line clear, score and restart");
        $finish;
    end
endmodule
