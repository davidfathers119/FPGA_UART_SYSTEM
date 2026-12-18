`timescale 1ns / 1ps
// Maze and 5x5 character artwork adapted from Pacman-on-FPGA by Emilio Kartono.
// See ../LICENSES/PACMAN-MIT.txt.
module game2_pacman #(
    parameter STEP_CYCLES = 18000000,
    parameter EFFECT_CYCLES = 500000000,
    parameter RETREAT_CYCLES = 500000000,
    parameter RESPAWN_CYCLES = 200000000
)(
    input clk, rst_n, active,
    input up_press, down_press, left_press, right_press, restart_press,
    input [8:0] display_addr,
    output reg [2:0] display_tile,
    output reg [4:0] pac_x, pac_y,
    output reg [4:0] ghost0_x, ghost0_y, ghost1_x, ghost1_y,
    output reg [4:0] ghost2_x, ghost2_y, ghost3_x, ghost3_y,
    output reg [1:0] direction,
    output reg [7:0] eaten,
    output reg started, game_over, won,
    output reg [1:0] power,
    output wire [2:0] power_seconds,
    output reg [1:0] lives,
    output reg respawn_protected,
    output reg [3:0] ghost_alive,
    output wire map_ready
);
    localparam UP = 0, RIGHT = 1, DOWN = 2, LEFT = 3;
    localparam POWER_NONE = 0, POWER_GHOST = 1, POWER_INVINCIBLE = 2,
               POWER_SLOW = 3;
    localparam INIT = 0, READY = 1, PLAYER_READ = 2, PLAYER_WAIT = 3,
               PLAYER_CHECK = 4, FALLBACK_READ = 5, FALLBACK_WAIT = 6,
               FALLBACK_CHECK = 7, PLAYER_COMMIT = 8, GHOST_READ = 9,
               GHOST_WAIT = 10, GHOST_CHECK = 11, AI_WAIT = 12,
               AI_CHECK = 13, AI_COMMIT = 14;
    localparam COUNT_WIDTH = STEP_CYCLES > 1 ? $clog2(STEP_CYCLES) : 1;
    localparam EFFECT_WIDTH = EFFECT_CYCLES > 1 ? $clog2(EFFECT_CYCLES) : 1;
    localparam RETREAT_WIDTH = RETREAT_CYCLES > 1 ? $clog2(RETREAT_CYCLES) : 1;
    localparam RESPAWN_WIDTH = RESPAWN_CYCLES > 1 ? $clog2(RESPAWN_CYCLES) : 1;
    reg [3:0] state;
    reg [COUNT_WIDTH-1:0] step_count;
    reg [8:0] init_index;
    reg [4:0] init_x, init_y;
    reg [1:0] wanted, trial_dir, ghost_index;
    reg has_direction;
    reg [3:0] ghost_reverse;
    reg [4:0] target_x, target_y;
    reg [8:0] logic_addr;
    reg write_map;
    reg [2:0] write_value;
    reg [2:0] logic_tile;
    reg [2:0] map [0:511];
    reg [EFFECT_WIDTH-1:0] effect_count;
    reg [1:0] slow_phase;
    reg [RETREAT_WIDTH-1:0] retreat_count;
    reg [RESPAWN_WIDTH-1:0] respawn_count;
    reg [1:0] retreat_moves, ai_direction, ai_attempt, ai_last_dir, ai_best_dir;
    reg [4:0] trail1_x, trail1_y, trail2_x, trail2_y;
    reg [4:0] ai_goal_x, ai_goal_y, ai_best_x, ai_best_y;
    reg [6:0] ai_best_distance;
    reg ai_best_valid, ai_best_reverse;
    reg [15:0] random_state;
    assign map_ready = state != INIT;
    assign power_seconds = power == POWER_NONE ? 3'd0 :
                           effect_count < EFFECT_CYCLES / 5 ? 3'd5 :
                           effect_count < (EFFECT_CYCLES / 5) * 2 ? 3'd4 :
                           effect_count < (EFFECT_CYCLES / 5) * 3 ? 3'd3 :
                           effect_count < (EFFECT_CYCLES / 5) * 4 ? 3'd2 : 3'd1;
    wire [62:0] init_row = initial_row(init_y);

    function [62:0] initial_row;
        input [4:0] row;
        begin
            case (row)
            5'd0: initial_row = 63'b000011011011011011011011011011011011011011011011011011011011000;
            5'd1: initial_row = 63'b000011010010010010010010010010011010010010010010010010010011000;
            5'd2: initial_row = 63'b000011001011011010011011011010011010011011011010011011001011000;
            5'd3: initial_row = 63'b000011010010010010010010010010010010010010010010010010010011000;
            5'd4: initial_row = 63'b000011010011011010011010011011011011011010011010011011010011000;
            5'd5: initial_row = 63'b000011010010010010011010010010011010010010011010010010010011000;
            5'd6: initial_row = 63'b000011011011011010011011011000011000011011011010011011011011000;
            5'd7: initial_row = 63'b000000000000011010011000000000000000000000011010011000000000000;
            5'd8: initial_row = 63'b011011011011011010011000011011100011011000011010011011011011011;
            5'd9: initial_row = 63'b000000000000000010000000011000000000011000000010000000000000000;
            5'd10: initial_row = 63'b011011011011011010011000011011011011011000011010011011011011011;
            5'd11: initial_row = 63'b000000000000011010011000000000000000000000011010011000000000000;
            5'd12: initial_row = 63'b000011011011011010011000011011011011011000011010011011011011000;
            5'd13: initial_row = 63'b000011010010010010010010010010011010010010010010010010010011000;
            5'd14: initial_row = 63'b000011010011011010011011011010011010011011011010011011010011000;
            5'd15: initial_row = 63'b000011001010011010010010010010010010010010010010011010001011000;
            5'd16: initial_row = 63'b000011011010011010011010011011011011011010011010011010011011000;
            5'd17: initial_row = 63'b000011010010010010011010010010011010010010011010010010010011000;
            5'd18: initial_row = 63'b000011010011011011011011011010011010011011011011011011010011000;
            5'd19: initial_row = 63'b000011010010010010010010010010010010010010010010010010010011000;
            5'd20: initial_row = 63'b000011011011011011011011011011011011011011011011011011011011000;
            default: initial_row = {21{3'b011}};
            endcase
        end
    endfunction

    function [4:0] next_x;
        input [4:0] x, y;
        input [1:0] dir;
        begin
            case (dir)
                LEFT:  next_x = x == 0 ? (y == 9 ? 20 : 31) : x - 1'b1;
                RIGHT: next_x = x == 20 ? (y == 9 ? 0 : 31) : x + 1'b1;
                default: next_x = x;
            endcase
        end
    endfunction

    function [4:0] next_y;
        input [4:0] y;
        input [1:0] dir;
        begin
            case (dir)
                UP: next_y = y == 0 ? 31 : y - 1'b1;
                DOWN: next_y = y == 20 ? 31 : y + 1'b1;
                default: next_y = y;
            endcase
        end
    endfunction

    function [8:0] address;
        input [4:0] x, y;
        begin
            address = y * 9'd21 + x;
        end
    endfunction

    wire target_valid = target_x < 21 && target_y < 21;
    wire target_open = target_valid && logic_tile != 3 && logic_tile != 4;
    wire [3:0] player_ghosts = {
        ghost_alive[3] && target_x == ghost3_x && target_y == ghost3_y,
        ghost_alive[2] && target_x == ghost2_x && target_y == ghost2_y,
        ghost_alive[1] && target_x == ghost1_x && target_y == ghost1_y,
        ghost_alive[0] && target_x == ghost0_x && target_y == ghost0_y
    };
    wire [1:0] collision_power = logic_tile == 5 ? POWER_GHOST :
                                 logic_tile == 6 ? POWER_INVINCIBLE :
                                 logic_tile == 7 ? POWER_SLOW : power;
    wire [6:0] ai_distance =
        (target_x > ai_goal_x ? target_x - ai_goal_x : ai_goal_x - target_x) +
        (target_y > ai_goal_y ? target_y - ai_goal_y : ai_goal_y - target_y);
    wire ai_reverse = ai_direction == (ai_last_dir + 2'd2);
    wire pac_on_ghost = (ghost_alive[0] && pac_x == ghost0_x && pac_y == ghost0_y) ||
                        (ghost_alive[1] && pac_x == ghost1_x && pac_y == ghost1_y) ||
                        (ghost_alive[2] && pac_x == ghost2_x && pac_y == ghost2_y) ||
                        (ghost_alive[3] && pac_x == ghost3_x && pac_y == ghost3_y);
    wire player_hit = state == PLAYER_COMMIT && !respawn_protected && |player_ghosts &&
                      (collision_power == POWER_NONE || collision_power == POWER_SLOW);
    wire ghost_hit = state == GHOST_CHECK && !respawn_protected && target_open &&
                     target_x == pac_x && target_y == pac_y &&
                     (power == POWER_NONE || power == POWER_SLOW);
    wire ai_hit = state == AI_COMMIT && !respawn_protected && ai_best_valid &&
                  !(ghost3_x == ai_goal_x && ghost3_y == ai_goal_y) &&
                  ai_best_x == pac_x && ai_best_y == pac_y &&
                  (power == POWER_NONE || power == POWER_SLOW);
    wire overlap_hit = state == READY && started && !game_over && !won &&
                       !respawn_protected && pac_on_ghost &&
                       (power == POWER_NONE || power == POWER_SLOW);
    wire lose_life = player_hit || ghost_hit || ai_hit || overlap_hit;
    reg [4:0] ghost_x, ghost_y;
    reg [1:0] ghost_dir;
    always @* begin
        case (ghost_index)
            0: begin ghost_x = ghost0_x; ghost_y = ghost0_y; ghost_dir = ghost_reverse[0] ? DOWN : UP; end
            1: begin ghost_x = ghost1_x; ghost_y = ghost1_y; ghost_dir = ghost_reverse[1] ? LEFT : RIGHT; end
            2: begin ghost_x = ghost2_x; ghost_y = ghost2_y; ghost_dir = ghost_reverse[2] ? UP : DOWN; end
            default: begin ghost_x = ghost3_x; ghost_y = ghost3_y; ghost_dir = ghost_reverse[3] ? RIGHT : LEFT; end
        endcase
    end

    always @* begin
        write_map = 0;
        write_value = 0;
        if (state == INIT && active) begin
            write_map = 1;
            if ((init_y == 2 || init_y == 15) && init_x == 2)
                write_value = 5;
            else if ((init_y == 2 || init_y == 15) && init_x == 18)
                write_value = 6;
            else if (init_y == 13 && (init_x == 5 || init_x == 15))
                write_value = 7;
            else
                write_value = init_row[init_x * 3 +: 3];
        end else if (state == PLAYER_COMMIT && active && target_open && !player_hit &&
                     (logic_tile == 1 || logic_tile == 2 ||
                      logic_tile == 5 || logic_tile == 6 || logic_tile == 7)) begin
            write_map = 1;
        end
    end

    always @(posedge clk) begin
        display_tile <= map[display_addr];
        logic_tile <= map[logic_addr];
        if (write_map)
            map[logic_addr] <= write_value;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= INIT;
            init_index <= 0; init_x <= 0; init_y <= 0; logic_addr <= 0;
            pac_x <= 2; pac_y <= 1;
            ghost0_x <= 5; ghost0_y <= 3;
            ghost1_x <= 10; ghost1_y <= 3;
            ghost2_x <= 15; ghost2_y <= 9;
            ghost3_x <= 13; ghost3_y <= 19;
            direction <= RIGHT; wanted <= RIGHT; trial_dir <= RIGHT;
            has_direction <= 0;
            target_x <= 2; target_y <= 1;
            ghost_index <= 0; ghost_reverse <= 0;
            eaten <= 0; started <= 0; game_over <= 0; won <= 0;
            step_count <= 0;
            power <= POWER_NONE; ghost_alive <= 4'b1111; effect_count <= 0; slow_phase <= 0;
            lives <= 3; respawn_protected <= 0; respawn_count <= 0;
            retreat_count <= 0; retreat_moves <= 0;
            trail1_x <= 2; trail1_y <= 1; trail2_x <= 2; trail2_y <= 1;
            ai_goal_x <= 0; ai_goal_y <= 0; ai_best_x <= 0; ai_best_y <= 0;
            ai_best_distance <= 0; ai_best_valid <= 0;
            ai_direction <= 0; ai_attempt <= 0; ai_last_dir <= LEFT;
            ai_best_dir <= LEFT; ai_best_reverse <= 0; random_state <= 16'h1;
        end else if (!active || (restart_press && (game_over || won))) begin
            state <= INIT;
            init_index <= 0; init_x <= 0; init_y <= 0; logic_addr <= 0;
            pac_x <= 2; pac_y <= 1;
            ghost0_x <= 5; ghost0_y <= 3;
            ghost1_x <= 10; ghost1_y <= 3;
            ghost2_x <= 15; ghost2_y <= 9;
            ghost3_x <= 13; ghost3_y <= 19;
            direction <= RIGHT; wanted <= RIGHT; trial_dir <= RIGHT;
            has_direction <= 0;
            target_x <= 2; target_y <= 1;
            ghost_index <= 0; ghost_reverse <= 0;
            eaten <= 0; started <= 0; game_over <= 0; won <= 0;
            step_count <= 0;
            power <= POWER_NONE; ghost_alive <= 4'b1111; effect_count <= 0; slow_phase <= 0;
            lives <= 3; respawn_protected <= 0; respawn_count <= 0;
            retreat_count <= 0; retreat_moves <= 0;
            trail1_x <= 2; trail1_y <= 1; trail2_x <= 2; trail2_y <= 1;
            ai_goal_x <= 0; ai_goal_y <= 0; ai_best_x <= 0; ai_best_y <= 0;
            ai_best_distance <= 0; ai_best_valid <= 0;
            ai_direction <= 0; ai_attempt <= 0; ai_last_dir <= LEFT;
            ai_best_dir <= LEFT; ai_best_reverse <= 0; random_state <= 16'h1;
        end else begin
            random_state <= {random_state[14:0],
                             random_state[15] ^ random_state[13] ^ random_state[12] ^ random_state[10]};
            if (started && !game_over && !won) begin
                if (respawn_protected) begin
                    if (respawn_count == RESPAWN_CYCLES - 1) begin
                        respawn_protected <= 0;
                        respawn_count <= 0;
                    end else
                        respawn_count <= respawn_count + 1'b1;
                end
                if (power != POWER_NONE) begin
                    if (effect_count == EFFECT_CYCLES - 1) begin
                        power <= POWER_NONE;
                        effect_count <= 0;
                    end else
                        effect_count <= effect_count + 1'b1;
                end
                if (ghost_alive[3]) begin
                    if (retreat_count == RETREAT_CYCLES - 1) begin
                        retreat_count <= 0;
                        if (retreat_moves == 0)
                            retreat_moves <= 3;
                    end else
                        retreat_count <= retreat_count + 1'b1;
                end
            end
            if (state != INIT && !game_over && !won) begin
                if (up_press) begin wanted <= UP; started <= 1; end
                else if (right_press) begin wanted <= RIGHT; started <= 1; end
                else if (down_press) begin wanted <= DOWN; started <= 1; end
                else if (left_press) begin wanted <= LEFT; started <= 1; end
            end
            case (state)
                INIT: begin
                    if (init_index == 440) begin
                        state <= READY;
                        step_count <= 0;
                    end else begin
                        init_index <= init_index + 1'b1;
                        logic_addr <= init_index + 1'b1;
                        if (init_x == 20) begin
                            init_x <= 0;
                            init_y <= init_y + 1'b1;
                        end else
                            init_x <= init_x + 1'b1;
                    end
                end
                READY: begin
                    if (started && !game_over && !won && !overlap_hit) begin
                        if (step_count == STEP_CYCLES - 1) begin
                            step_count <= 0;
                            state <= PLAYER_READ;
                        end else
                            step_count <= step_count + 1'b1;
                    end
                end
                PLAYER_READ: begin
                    trial_dir <= wanted;
                    target_x <= next_x(pac_x, pac_y, wanted);
                    target_y <= next_y(pac_y, wanted);
                    logic_addr <= address(next_x(pac_x, pac_y, wanted), next_y(pac_y, wanted));
                    state <= PLAYER_WAIT;
                end
                PLAYER_WAIT: state <= PLAYER_CHECK;
                PLAYER_CHECK: begin
                    if (target_open)
                        state <= PLAYER_COMMIT;
                    else if (has_direction)
                        state <= FALLBACK_READ;
                    else begin
                        ghost_index <= 0;
                        state <= GHOST_READ;
                    end
                end
                FALLBACK_READ: begin
                    trial_dir <= direction;
                    target_x <= next_x(pac_x, pac_y, direction);
                    target_y <= next_y(pac_y, direction);
                    logic_addr <= address(next_x(pac_x, pac_y, direction), next_y(pac_y, direction));
                    state <= FALLBACK_WAIT;
                end
                FALLBACK_WAIT: state <= FALLBACK_CHECK;
                FALLBACK_CHECK: begin
                    if (target_open)
                        state <= PLAYER_COMMIT;
                    else begin
                        ghost_index <= 0;
                        state <= GHOST_READ;
                    end
                end
                PLAYER_COMMIT: begin
                    pac_x <= target_x;
                    pac_y <= target_y;
                    trail2_x <= trail1_x; trail2_y <= trail1_y;
                    trail1_x <= pac_x; trail1_y <= pac_y;
                    direction <= trial_dir;
                    has_direction <= 1;
                    if (logic_tile == 5 || logic_tile == 6 || logic_tile == 7) begin
                        power <= logic_tile == 5 ? POWER_GHOST :
                                 logic_tile == 6 ? POWER_INVINCIBLE : POWER_SLOW;
                        effect_count <= 0;
                        slow_phase <= 0;
                    end
                    if (collision_power == POWER_INVINCIBLE)
                        ghost_alive <= ghost_alive & ~player_ghosts;
                    if (player_hit) begin
                        state <= READY;
                    end else if (logic_tile == 1 || logic_tile == 2 ||
                                 logic_tile == 5 || logic_tile == 6 || logic_tile == 7) begin
                        eaten <= eaten + 1'b1;
                        if (eaten == 150) begin
                            won <= 1;
                            state <= READY;
                        end else begin
                            ghost_index <= 0;
                            state <= GHOST_READ;
                        end
                    end else begin
                        ghost_index <= 0;
                        state <= GHOST_READ;
                    end
                end
                GHOST_READ: begin
                    if (ghost_index == 0 && power == POWER_SLOW && slow_phase != 3) begin
                        slow_phase <= slow_phase + 1'b1;
                        state <= READY;
                    end else if (!ghost_alive[ghost_index]) begin
                        if (ghost_index == 0 && power == POWER_SLOW)
                            slow_phase <= 0;
                        if (ghost_index == 3)
                            state <= READY;
                        else
                            ghost_index <= ghost_index + 1'b1;
                    end else if (ghost_index == 3) begin
                        ai_goal_x <= retreat_moves != 0 ? 13 : trail2_x;
                        ai_goal_y <= retreat_moves != 0 ? 19 : trail2_y;
                        ai_direction <= random_state[1:0];
                        ai_attempt <= 0;
                        ai_best_valid <= 0;
                        target_x <= next_x(ghost_x, ghost_y, random_state[1:0]);
                        target_y <= next_y(ghost_y, random_state[1:0]);
                        logic_addr <= address(next_x(ghost_x, ghost_y, random_state[1:0]),
                                              next_y(ghost_y, random_state[1:0]));
                        state <= AI_WAIT;
                    end else begin
                        if (ghost_index == 0 && power == POWER_SLOW)
                            slow_phase <= 0;
                        target_x <= next_x(ghost_x, ghost_y, ghost_dir);
                        target_y <= next_y(ghost_y, ghost_dir);
                        logic_addr <= address(next_x(ghost_x, ghost_y, ghost_dir), next_y(ghost_y, ghost_dir));
                        state <= GHOST_WAIT;
                    end
                end
                GHOST_WAIT: state <= GHOST_CHECK;
                GHOST_CHECK: begin
                    if (!target_open)
                        ghost_reverse[ghost_index] <= ~ghost_reverse[ghost_index];
                    else if (!ghost_hit) begin
                        if (target_x == pac_x && target_y == pac_y && power == POWER_INVINCIBLE)
                            ghost_alive[ghost_index] <= 0;
                        else begin
                            case (ghost_index)
                                0: begin ghost0_x <= target_x; ghost0_y <= target_y; end
                                1: begin ghost1_x <= target_x; ghost1_y <= target_y; end
                                2: begin ghost2_x <= target_x; ghost2_y <= target_y; end
                                3: begin ghost3_x <= target_x; ghost3_y <= target_y; end
                            endcase
                        end
                    end
                    if (ghost_index == 3 || ghost_hit)
                        state <= READY;
                    else begin
                        ghost_index <= ghost_index + 1'b1;
                        state <= GHOST_READ;
                    end
                end
                AI_WAIT: state <= AI_CHECK;
                AI_CHECK: begin
                    if (target_open && (!ai_best_valid ||
                        (ai_best_reverse && !ai_reverse) ||
                        (ai_best_reverse == ai_reverse && ai_distance < ai_best_distance))) begin
                        ai_best_valid <= 1;
                        ai_best_distance <= ai_distance;
                        ai_best_x <= target_x;
                        ai_best_y <= target_y;
                        ai_best_dir <= ai_direction;
                        ai_best_reverse <= ai_reverse;
                    end
                    if (ai_attempt == 3)
                        state <= AI_COMMIT;
                    else begin
                        ai_attempt <= ai_attempt + 1'b1;
                        ai_direction <= ai_direction + 1'b1;
                        target_x <= next_x(ghost3_x, ghost3_y, ai_direction + 2'd1);
                        target_y <= next_y(ghost3_y, ai_direction + 2'd1);
                        logic_addr <= address(next_x(ghost3_x, ghost3_y, ai_direction + 2'd1),
                                              next_y(ghost3_y, ai_direction + 2'd1));
                        state <= AI_WAIT;
                    end
                end
                AI_COMMIT: begin
                    if (retreat_moves != 0)
                        retreat_moves <= retreat_moves - 1'b1;
                    if (ai_best_valid && !ai_hit &&
                        !(ghost3_x == ai_goal_x && ghost3_y == ai_goal_y)) begin
                        if (ai_best_x == pac_x && ai_best_y == pac_y &&
                                 power == POWER_INVINCIBLE)
                            ghost_alive[3] <= 0;
                        else begin
                            ghost3_x <= ai_best_x;
                            ghost3_y <= ai_best_y;
                            ai_last_dir <= ai_best_dir;
                        end
                    end
                    state <= READY;
                end
                default: state <= INIT;
            endcase
            if (lose_life) begin
                lives <= lives - 1'b1;
                game_over <= lives == 1;
                state <= READY;
                pac_x <= 2; pac_y <= 1;
                direction <= RIGHT; wanted <= RIGHT; trial_dir <= RIGHT;
                has_direction <= 0; started <= 0; step_count <= 0;
                trail1_x <= 2; trail1_y <= 1; trail2_x <= 2; trail2_y <= 1;
                power <= POWER_NONE; effect_count <= 0; slow_phase <= 0;
                respawn_protected <= lives > 1; respawn_count <= 0;
            end
        end
    end
endmodule
