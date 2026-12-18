`timescale 1ns / 1ps
module game1_display(
    input clk, rst_n,
    input [9:0] x, y,
    input [139:0] board,
    input [15:0] piece,
    input signed [5:0] piece_x,
    input [3:0] piece_y,
    input [2:0] next_type,
    input [9:0] score,
    input running, game_over,
    input [13:0] hidden_rows,
    input piece_visible,
    output reg [11:0] pixel
);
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

    function [34:0] glyph;
        input [7:0] c;
        begin
            case (c)
                "A": glyph = 35'b01110_10001_10001_11111_10001_10001_10001;
                "C": glyph = 35'b01111_10000_10000_10000_10000_10000_01111;
                "E": glyph = 35'b11111_10000_10000_11110_10000_10000_11111;
                "G": glyph = 35'b01111_10000_10000_10111_10001_10001_01111;
                "M": glyph = 35'b10001_11011_10101_10101_10001_10001_10001;
                "N": glyph = 35'b10001_11001_10101_10011_10001_10001_10001;
                "O": glyph = 35'b01110_10001_10001_10001_10001_10001_01110;
                "P": glyph = 35'b11110_10001_10001_11110_10000_10000_10000;
                "R": glyph = 35'b11110_10001_10001_11110_10100_10010_10001;
                "S": glyph = 35'b01111_10000_10000_01110_00001_00001_11110;
                "T": glyph = 35'b11111_00100_00100_00100_00100_00100_00100;
                "U": glyph = 35'b10001_10001_10001_10001_10001_10001_01110;
                "V": glyph = 35'b10001_10001_10001_10001_10001_01010_00100;
                "X": glyph = 35'b10001_10001_01010_00100_01010_10001_10001;
                "0": glyph = 35'b01110_10001_10011_10101_11001_10001_01110;
                "1": glyph = 35'b00100_01100_00100_00100_00100_00100_01110;
                "2": glyph = 35'b01110_10001_00001_00010_00100_01000_11111;
                "3": glyph = 35'b11110_00001_00001_01110_00001_00001_11110;
                "4": glyph = 35'b00010_00110_01010_10010_11111_00010_00010;
                "5": glyph = 35'b11111_10000_10000_11110_00001_00001_11110;
                "6": glyph = 35'b01110_10000_10000_11110_10001_10001_01110;
                "7": glyph = 35'b11111_00001_00010_00100_01000_01000_01000;
                "8": glyph = 35'b01110_10001_10001_01110_10001_10001_01110;
                "9": glyph = 35'b01110_10001_10001_01111_00001_00001_01110;
                default: glyph = 0;
            endcase
        end
    endfunction

    wire [9:0] play_x = x - 10'd310;
    wire [9:0] play_y = y - 10'd80;
    reg [3:0] col, row;
    wire signed [11:0] local_col = $signed({1'b0, col}) - piece_x;
    wire signed [11:0] local_row = $signed({1'b0, row}) - $signed({1'b0, piece_y});
    wire [9:0] preview_x = x - 10'd120;
    reg [2:0] preview_col, preview_row;
    wire [15:0] next_piece = shape(next_type);
    reg [7:0] character, character_next;
    reg [9:0] text_y;
    wire [9:0] text_x = x - 10'd40;
    wire [4:0] char_index = text_x >> 5;
    reg [2:0] glyph_x, glyph_y;
    reg in_text, in_board, in_preview, in_border, grid_line;
    wire [34:0] glyph_bits = glyph(character);
    reg moving_pixel, fixed_pixel, preview_pixel;
    always @* begin
        moving_pixel = 0;
        fixed_pixel = 0;
        preview_pixel = 0;
        if (in_board && !hidden_rows[row]) begin
            fixed_pixel = board[row * 10 + col];
            if (piece_visible && local_col >= 0 && local_col < 4 && local_row >= 0 && local_row < 4)
                moving_pixel = piece[local_row * 4 + local_col];
        end
        if (in_preview)
            preview_pixel = next_piece[preview_row * 4 + preview_col];
    end

    always @* begin
        character_next = " ";
        text_y = 0;
        if (y >= 80 && y < 108) begin
            text_y = 80;
            case (char_index)
                0: character_next = "N"; 1: character_next = "E";
                2: character_next = "X"; 3: character_next = "T";
            endcase
        end else if (y >= 245 && y < 273) begin
            text_y = 245;
            case (char_index)
                0: character_next = "S"; 1: character_next = "C"; 2: character_next = "O";
                3: character_next = "R"; 4: character_next = "E";
            endcase
        end else if (y >= 280 && y < 308) begin
            text_y = 280;
            case (char_index)
                0: character_next = "0" + (score / 100);
                1: character_next = "0" + ((score / 10) % 10);
                2: character_next = "0" + (score % 10);
            endcase
        end else if (y >= 405 && y < 433) begin
            text_y = 405;
            if (game_over) begin
                case (char_index)
                    0: character_next = "G"; 1: character_next = "A"; 2: character_next = "M";
                    3: character_next = "E"; 5: character_next = "O"; 6: character_next = "V";
                    7: character_next = "E"; 8: character_next = "R";
                endcase
            end else if (!running) begin
                case (char_index)
                    0: character_next = "P"; 1: character_next = "A"; 2: character_next = "U";
                    3: character_next = "S"; 4: character_next = "E";
                endcase
            end
        end
    end

    // Two 100 MHz pipeline stages settle before the next 25 MHz pixel enable.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col <= 0; row <= 0;
            preview_col <= 0; preview_row <= 0;
            character <= " "; glyph_x <= 0; glyph_y <= 0;
            in_text <= 0; in_board <= 0; in_preview <= 0; in_border <= 0;
            grid_line <= 0;
            pixel <= 0;
        end else begin
            col <= play_x / 20;
            row <= play_y / 20;
            preview_col <= preview_x / 20;
            if (y >= 125 && y < 145)
                preview_row <= 0;
            else if (y >= 145 && y < 165)
                preview_row <= 1;
            else if (y >= 165 && y < 185)
                preview_row <= 2;
            else if (y >= 185 && y < 205)
                preview_row <= 3;
            else
                preview_row <= 0;
            character <= character_next;
            glyph_x <= text_x[4:2];
            glyph_y <= (y - text_y) >> 2;
            in_text <= x >= 40 && (y - text_y) < 28;
            in_board <= x >= 310 && x < 510 && y >= 80 && y < 360;
            grid_line <= (play_x % 20 == 0) || (play_y % 20 == 0);
            in_preview <= x >= 120 && x < 200 && y >= 125 && y < 205;
            in_border <= x >= 300 && x < 520 && y >= 70 && y < 370 &&
                         (x < 310 || x >= 510 || y < 80 || y >= 360);
            pixel <= 12'h000;
            if (in_border) pixel <= 12'hfff;
            if (in_board) pixel <= 12'h333;
            if (fixed_pixel) pixel <= 12'h0ff;
            if (moving_pixel) pixel <= 12'hff0;
            if (in_board && grid_line) pixel <= 12'h000;
            if (preview_pixel) pixel <= 12'hf80;
            if (in_text && glyph_x < 5 && glyph_y < 7 &&
                glyph_bits[34 - (glyph_y * 5 + glyph_x)])
                pixel <= 12'hfff;
        end
    end
endmodule
