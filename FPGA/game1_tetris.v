`timescale 1ns / 1ps
// 10x14 playfield and the seven tetrominoes from the supplied Tetris project.
module game1_tetris #(
    parameter FALL_CYCLES = 100000000,
    parameter FLASH_HALF_CYCLES = 25000000
)(
    input clk, rst_n, active,
    input start_press, left_press, right_press, rotate_press, drop_press,
    output reg [139:0] board,
    output reg [15:0] piece,
    output reg signed [5:0] piece_x,
    output reg [3:0] piece_y,
    output reg [2:0] next_type,
    output reg [9:0] score,
    output reg running, game_over,
    output wire [13:0] hidden_rows,
    output wire piece_visible
);
    localparam PLAY = 0, DROP = 1, LOCK = 2, CLEAR = 3, SPAWN = 4, LOCK_WRITE = 5,
               CHECK_ROWS = 6, FLASH = 7;
    reg [2:0] state;
    reg [3:0] clear_row;
    reg [3:0] lock_i;
    reg [7:0] lock_index;
    reg lock_bit;
    reg [26:0] fall_count;
    localparam FLASH_COUNT_WIDTH = FLASH_HALF_CYCLES > 1 ? $clog2(FLASH_HALF_CYCLES) : 1;
    reg [FLASH_COUNT_WIDTH-1:0] flash_count;
    reg [2:0] flash_phase;
    reg [13:0] flash_rows;
    wire [13:0] full_rows;
    genvar r;
    generate
        for (r = 0; r < 14; r = r + 1) begin : gen_full_rows
            assign full_rows[r] = &board[r * 10 +: 10];
        end
    endgenerate
    assign hidden_rows = state == FLASH && flash_phase[0] ? flash_rows : 14'd0;
    assign piece_visible = state == PLAY || state == DROP || state == LOCK || state == LOCK_WRITE;
    reg can_left, can_right, can_down, can_rotate, can_spawn;
    reg collision_ready;
    reg [3:0] pending;
    integer row;

    function [15:0] shape;
        input [2:0] kind;
        begin
            case (kind)
                0: shape = 16'h0720;
                1: shape = 16'h0660;
                2: shape = 16'h00f0;
                3: shape = 16'h0360;
                4: shape = 16'h0630;
                5: shape = 16'h0740;
                default: shape = 16'h0e20;
            endcase
        end
    endfunction

    function [15:0] rotate;
        input [15:0] original;
        integer x, y;
        begin
            rotate = 0;
            for (y = 0; y < 4; y = y + 1)
                for (x = 0; x < 4; x = x + 1)
                    rotate[x * 4 + 3 - y] = original[y * 4 + x];
        end
    endfunction

    function fits;
        input [139:0] map;
        input [15:0] block;
        input integer px, py;
        integer x, y, bx, by;
        begin
            fits = 1'b1;
            for (y = 0; y < 4; y = y + 1)
                for (x = 0; x < 4; x = x + 1)
                    if (block[y * 4 + x]) begin
                        bx = px + x;
                        by = py + y;
                        if (bx < 0 || bx >= 10 || by < 0 || by >= 14)
                            fits = 1'b0;
                        else if (map[by * 10 + bx])
                            fits = 1'b0;
                    end
        end
    endfunction

    wire [15:0] rotated = rotate(piece);
    always @(posedge clk) begin
        can_left <= fits(board, piece, $signed(piece_x) - 1, piece_y);
        can_right <= fits(board, piece, $signed(piece_x) + 1, piece_y);
        can_down <= fits(board, piece, $signed(piece_x), piece_y + 1);
        can_rotate <= fits(board, rotated, $signed(piece_x), piece_y);
        can_spawn <= fits(board, shape(next_type), 3, 0);
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            board <= 0;
            piece <= 16'h0720;
            piece_x <= 3;
            piece_y <= 0;
            next_type <= 1;
            score <= 0;
            running <= 0;
            game_over <= 0;
            state <= PLAY;
            clear_row <= 13;
            lock_i <= 0;
            lock_index <= 0;
            lock_bit <= 0;
            fall_count <= 0;
            flash_count <= 0;
            flash_phase <= 0;
            flash_rows <= 0;
            collision_ready <= 0;
            pending <= 0;
        end else if (!active) begin
            board <= 0;
            piece <= 16'h0720;
            piece_x <= 3;
            piece_y <= 0;
            next_type <= 1;
            score <= 0;
            running <= 0;
            game_over <= 0;
            state <= PLAY;
            clear_row <= 13;
            lock_i <= 0;
            lock_index <= 0;
            lock_bit <= 0;
            fall_count <= 0;
            flash_count <= 0;
            flash_phase <= 0;
            flash_rows <= 0;
            collision_ready <= 0;
            pending <= 0;
        end else if (start_press) begin
            pending <= 0;
            if (game_over) begin
                board <= 0;
                piece <= 16'h0720;
                piece_x <= 3;
                piece_y <= 0;
                next_type <= 1;
                score <= 0;
                running <= 1;
                game_over <= 0;
                state <= PLAY;
                clear_row <= 13;
                lock_i <= 0;
                lock_index <= 0;
                lock_bit <= 0;
                fall_count <= 0;
                flash_count <= 0;
                flash_phase <= 0;
                flash_rows <= 0;
                collision_ready <= 0;
            end else
                running <= !running;
        end else if (running) begin
            collision_ready <= 1;
            if (state != PLAY)
                pending <= 0;
            else if (!collision_ready)
                pending <= pending | {drop_press, rotate_press, right_press, left_press};
            else
                pending <= 0;
            case (state)
                PLAY: begin
                    if (!collision_ready) begin
                        // Wait for collision results after a board or piece change.
                    end else if (drop_press || pending[3]) begin
                        state <= DROP;
                        fall_count <= 0;
                    end else begin
                        if ((left_press || pending[0]) && !(right_press || pending[1]) && can_left) begin
                            piece_x <= piece_x - 1'b1;
                            collision_ready <= 0;
                        end else if ((right_press || pending[1]) && !(left_press || pending[0]) && can_right) begin
                            piece_x <= piece_x + 1'b1;
                            collision_ready <= 0;
                        end else if ((rotate_press || pending[2]) && can_rotate) begin
                            piece <= rotated;
                            collision_ready <= 0;
                        end else if (fall_count == FALL_CYCLES - 1) begin
                            fall_count <= 0;
                            if (can_down) begin
                                piece_y <= piece_y + 1'b1;
                                collision_ready <= 0;
                            end else
                                state <= LOCK;
                        end
                        if (fall_count != FALL_CYCLES - 1)
                            fall_count <= fall_count + 1'b1;
                    end
                end
                DROP: begin
                    if (!collision_ready) begin
                    end else if (can_down) begin
                        piece_y <= piece_y + 1'b1;
                        collision_ready <= 0;
                    end else
                        state <= LOCK;
                end
                LOCK: begin
                    lock_index <= ($signed({1'b0, piece_y}) + $signed({1'b0, lock_i[3:2]})) * 10 +
                                  $signed(piece_x) + $signed({1'b0, lock_i[1:0]});
                    lock_bit <= piece[lock_i];
                    state <= LOCK_WRITE;
                end
                LOCK_WRITE: begin
                    if (lock_bit)
                        board[lock_index] <= 1'b1;
                    collision_ready <= 0;
                    if (lock_i == 15) begin
                        lock_i <= 0;
                        clear_row <= 13;
                        state <= CHECK_ROWS;
                    end else begin
                        lock_i <= lock_i + 1'b1;
                        state <= LOCK;
                    end
                end
                CHECK_ROWS: begin
                    if (|full_rows) begin
                        flash_rows <= full_rows;
                        flash_count <= 0;
                        flash_phase <= 0;
                        state <= FLASH;
                    end else
                        state <= CLEAR;
                end
                FLASH: begin
                    if (flash_count == FLASH_HALF_CYCLES - 1) begin
                        flash_count <= 0;
                        if (flash_phase == 7) begin
                            flash_rows <= 0;
                            state <= CLEAR;
                        end else
                            flash_phase <= flash_phase + 1'b1;
                    end else
                        flash_count <= flash_count + 1'b1;
                end
                CLEAR: begin
                    if (&board[clear_row * 10 +: 10]) begin
                        for (row = 13; row > 0; row = row - 1)
                            if (row <= clear_row)
                                board[row * 10 +: 10] <= board[(row - 1) * 10 +: 10];
                        board[9:0] <= 0;
                        collision_ready <= 0;
                        if (score < 999)
                            score <= score + 1'b1;
                    end else if (clear_row == 0)
                        state <= SPAWN;
                    else
                        clear_row <= clear_row - 1'b1;
                end
                SPAWN: begin
                    if (!collision_ready) begin
                    end else if (can_spawn) begin
                        piece <= shape(next_type);
                        piece_x <= 3;
                        piece_y <= 0;
                        next_type <= next_type == 6 ? 0 : next_type + 1'b1;
                        fall_count <= 0;
                        state <= PLAY;
                        collision_ready <= 0;
                    end else begin
                        game_over <= 1;
                        running <= 0;
                    end
                end
                default: state <= PLAY;
            endcase
        end
    end
endmodule
