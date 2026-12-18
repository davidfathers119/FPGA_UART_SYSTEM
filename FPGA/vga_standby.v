`timescale 1ns / 1ps
// DVD-only standby extracted from HW_06\Pattern.v.
// 100 MHz system clock, 25 MHz pixel enable, 640x480 at approximately 59.52 Hz.
module vga_standby(
    input clk,
    input rst_n,
    input game_active,
    input [11:0] game_pixel,
    input spectrum_active,
    input [255:0] spectrum_heights,
    input [767:0] waveform_samples,
    output [9:0] game_x,
    output [9:0] game_y,
    output reg hsync,
    output reg vsync,
    output reg [3:0] R,
    output reg [3:0] G,
    output reg [3:0] B
);
    reg [1:0] pixel_div;
    wire pixel_tick = pixel_div == 2'd3;
    reg [9:0] x_cnt, y_cnt;
    wire line_end = x_cnt == 10'd799;
    wire frame_end = line_end && y_cnt == 10'd524;
    wire video_active = x_cnt >= 10'd144 && x_cnt < 10'd784 &&
                        y_cnt >= 10'd35 && y_cnt < 10'd515;
    wire [9:0] xpos = x_cnt - 10'd144;
    wire [9:0] ypos = y_cnt - 10'd35;
    assign game_x = xpos;
    assign game_y = ypos;
    localparam [9:0] TIME_LEFT = 10'd72, TIME_RIGHT = 10'd584;
    localparam [9:0] TIME_TOP = 10'd48, TIME_BOTTOM = 10'd176;
    localparam [9:0] FREQ_LEFT = 10'd72, FREQ_RIGHT = 10'd592;
    localparam [9:0] FREQ_BAR_LEFT = 10'd80, FREQ_BAR_RIGHT = 10'd592;
    localparam [9:0] FREQ_TOP = 10'd236, FREQ_BOTTOM = 10'd416;

    localparam [5:0] LABEL_TIME = 0, LABEL_ADC = 1, LABEL_MS = 2,
                     LABEL_FREQ = 3, LABEL_HZ = 5,
                     LABEL_0 = 6, LABEL_16 = 7, LABEL_32 = 8, LABEL_48 = 9,
                     LABEL_63 = 10, LABEL_2048 = 11, LABEL_4095 = 12,
                     LABEL_180 = 13, LABEL_120 = 14, LABEL_60 = 15,
                     LABEL_100 = 16, LABEL_200 = 17, LABEL_300 = 18,
                     LABEL_400 = 19, LABEL_500 = 20, LABEL_REL_MAG = 21;

    function [14:0] font3x5;
        input [7:0] character;
        begin
            case (character)
                "A": font3x5 = {3'b010, 3'b101, 3'b111, 3'b101, 3'b101};
                "B": font3x5 = {3'b110, 3'b101, 3'b110, 3'b101, 3'b110};
                "C": font3x5 = {3'b011, 3'b100, 3'b100, 3'b100, 3'b011};
                "D": font3x5 = {3'b110, 3'b101, 3'b101, 3'b101, 3'b110};
                "E": font3x5 = {3'b111, 3'b100, 3'b110, 3'b100, 3'b111};
                "F": font3x5 = {3'b111, 3'b100, 3'b110, 3'b100, 3'b100};
                "G": font3x5 = {3'b011, 3'b100, 3'b101, 3'b101, 3'b011};
                "H": font3x5 = {3'b101, 3'b101, 3'b111, 3'b101, 3'b101};
                "I": font3x5 = {3'b111, 3'b010, 3'b010, 3'b010, 3'b111};
                "L": font3x5 = {3'b100, 3'b100, 3'b100, 3'b100, 3'b111};
                "M": font3x5 = {3'b101, 3'b111, 3'b111, 3'b101, 3'b101};
                "N": font3x5 = {3'b110, 3'b101, 3'b101, 3'b101, 3'b101};
                "O": font3x5 = {3'b010, 3'b101, 3'b101, 3'b101, 3'b010};
                "Q": font3x5 = {3'b010, 3'b101, 3'b101, 3'b111, 3'b011};
                "R": font3x5 = {3'b110, 3'b101, 3'b110, 3'b101, 3'b101};
                "S": font3x5 = {3'b011, 3'b100, 3'b010, 3'b001, 3'b110};
                "T": font3x5 = {3'b111, 3'b010, 3'b010, 3'b010, 3'b010};
                "U": font3x5 = {3'b101, 3'b101, 3'b101, 3'b101, 3'b111};
                "V": font3x5 = {3'b101, 3'b101, 3'b101, 3'b101, 3'b010};
                "Z": font3x5 = {3'b111, 3'b001, 3'b010, 3'b100, 3'b111};
                " ": font3x5 = 15'b0;
                "0": font3x5 = {3'b111, 3'b101, 3'b101, 3'b101, 3'b111};
                "1": font3x5 = {3'b010, 3'b110, 3'b010, 3'b010, 3'b111};
                "2": font3x5 = {3'b110, 3'b001, 3'b010, 3'b100, 3'b111};
                "3": font3x5 = {3'b110, 3'b001, 3'b010, 3'b001, 3'b110};
                "4": font3x5 = {3'b101, 3'b101, 3'b111, 3'b001, 3'b001};
                "5": font3x5 = {3'b111, 3'b100, 3'b110, 3'b001, 3'b110};
                "6": font3x5 = {3'b011, 3'b100, 3'b110, 3'b101, 3'b010};
                "7": font3x5 = {3'b111, 3'b001, 3'b010, 3'b010, 3'b010};
                "8": font3x5 = {3'b010, 3'b101, 3'b010, 3'b101, 3'b010};
                "9": font3x5 = {3'b010, 3'b101, 3'b011, 3'b001, 3'b110};
                default: font3x5 = 15'b0;
            endcase
        end
    endfunction

    function [7:0] label_character;
        input [5:0] label;
        input [3:0] character_index;
        begin
            label_character = " ";
            case (label)
                LABEL_TIME: case (character_index)
                    0: label_character = "T"; 1: label_character = "I";
                    2: label_character = "M"; 3: label_character = "E";
                    default: label_character = " ";
                endcase
                LABEL_ADC: case (character_index)
                    0: label_character = "A"; 1: label_character = "D";
                    2: label_character = "C"; 3: label_character = " ";
                    4: label_character = "C"; 5: label_character = "O";
                    6: label_character = "U"; 7: label_character = "N";
                    8: label_character = "T"; default: label_character = " ";
                endcase
                LABEL_MS: case (character_index)
                    0: label_character = "M"; 1: label_character = "S";
                    default: label_character = " ";
                endcase
                LABEL_FREQ: case (character_index)
                    0: label_character = "F"; 1: label_character = "R";
                    2: label_character = "E"; 3: label_character = "Q";
                    default: label_character = " ";
                endcase
                LABEL_REL_MAG: case (character_index)
                    0: label_character = "R"; 1: label_character = "E";
                    2: label_character = "L"; 3: label_character = " ";
                    4: label_character = "M"; 5: label_character = "A";
                    6: label_character = "G"; default: label_character = " ";
                endcase
                LABEL_HZ: case (character_index)
                    0: label_character = "H"; 1: label_character = "Z";
                    default: label_character = " ";
                endcase
                LABEL_0: case (character_index)
                    0: label_character = "0"; default: label_character = " ";
                endcase
                LABEL_16: case (character_index)
                    0: label_character = "1"; 1: label_character = "6";
                    default: label_character = " ";
                endcase
                LABEL_32: case (character_index)
                    0: label_character = "3"; 1: label_character = "2";
                    default: label_character = " ";
                endcase
                LABEL_48: case (character_index)
                    0: label_character = "4"; 1: label_character = "8";
                    default: label_character = " ";
                endcase
                LABEL_63: case (character_index)
                    0: label_character = "6"; 1: label_character = "3";
                    default: label_character = " ";
                endcase
                LABEL_2048: case (character_index)
                    0: label_character = "2"; 1: label_character = "0";
                    2: label_character = "4"; 3: label_character = "8";
                    default: label_character = " ";
                endcase
                LABEL_4095: case (character_index)
                    0: label_character = "4"; 1: label_character = "0";
                    2: label_character = "9"; 3: label_character = "5";
                    default: label_character = " ";
                endcase
                LABEL_180: case (character_index)
                    0: label_character = "1"; 1: label_character = "8";
                    2: label_character = "0"; default: label_character = " ";
                endcase
                LABEL_120: case (character_index)
                    0: label_character = "1"; 1: label_character = "2";
                    2: label_character = "0"; default: label_character = " ";
                endcase
                LABEL_60: case (character_index)
                    0: label_character = "6"; 1: label_character = "0";
                    default: label_character = " ";
                endcase
                LABEL_100: case (character_index)
                    0: label_character = "1"; 1: label_character = "0";
                    2: label_character = "0"; default: label_character = " ";
                endcase
                LABEL_200: case (character_index)
                    0: label_character = "2"; 1: label_character = "0";
                    2: label_character = "0"; default: label_character = " ";
                endcase
                LABEL_300: case (character_index)
                    0: label_character = "3"; 1: label_character = "0";
                    2: label_character = "0"; default: label_character = " ";
                endcase
                LABEL_400: case (character_index)
                    0: label_character = "4"; 1: label_character = "0";
                    2: label_character = "0"; default: label_character = " ";
                endcase
                LABEL_500: case (character_index)
                    0: label_character = "5"; 1: label_character = "0";
                    2: label_character = "0"; default: label_character = " ";
                endcase
                default: label_character = " ";
            endcase
        end
    endfunction

    function label_pixel;
        input [9:0] pixel_x, pixel_y, start_x, start_y;
        input [5:0] label;
        input [3:0] text_length;
        reg [9:0] relative_x, relative_y;
        reg [3:0] character_index;
        reg [1:0] glyph_x;
        reg [7:0] character;
        reg [14:0] glyph;
        begin
            label_pixel = 1'b0;
            if (pixel_x >= start_x && pixel_y >= start_y) begin
                relative_x = pixel_x - start_x;
                relative_y = pixel_y - start_y;
                if (relative_x < {text_length, 2'b00} && relative_y < 10'd5) begin
                    character_index = relative_x[5:2];
                    glyph_x = relative_x[1:0];
                    character = label_character(label, character_index);
                    glyph = font3x5(character);
                    if (glyph_x < 3)
                        label_pixel = glyph[14 - (relative_y * 3) - glyph_x];
                end
            end
        end
    endfunction

    wire [5:0] time_index = (xpos - TIME_LEFT) >> 3;
    wire [11:0] time_sample = waveform_samples[time_index * 12 +: 12];
    wire [9:0] time_sample_y = TIME_BOTTOM - {3'b0, time_sample[11:5]};
    wire time_trace = xpos >= TIME_LEFT && xpos < TIME_RIGHT &&
                      ypos >= TIME_TOP && ypos <= TIME_BOTTOM &&
                      ypos == time_sample_y;
    wire [9:0] spectrum_x = xpos - FREQ_BAR_LEFT;
    wire [4:0] spectrum_bin = spectrum_x[8:4];
    wire [7:0] spectrum_height = spectrum_heights[{spectrum_bin, 3'b000} +: 8];
    wire [9:0] spectrum_bar_top = FREQ_BOTTOM - {2'b0, spectrum_height};
    wire spectrum_bar = xpos >= FREQ_BAR_LEFT && xpos < FREQ_BAR_RIGHT &&
                        spectrum_x[3:0] >= 4'd2 && spectrum_x[3:0] < 4'd14 &&
                        ypos >= spectrum_bar_top && ypos < FREQ_BOTTOM;
    wire time_axis = (xpos == TIME_LEFT && ypos >= TIME_TOP && ypos <= TIME_BOTTOM) ||
                     (ypos == TIME_BOTTOM && xpos >= TIME_LEFT && xpos <= TIME_RIGHT);
    wire time_grid =
        ((xpos == 10'd200 || xpos == 10'd328 || xpos == 10'd456 || xpos == 10'd576) &&
         ypos >= TIME_TOP && ypos <= TIME_BOTTOM) ||
        ((ypos == TIME_TOP || ypos == 10'd112) && xpos >= TIME_LEFT && xpos <= TIME_RIGHT);
    wire spectrum_axis = (xpos == FREQ_LEFT && ypos >= FREQ_TOP && ypos <= FREQ_BOTTOM) ||
                         (ypos == FREQ_BOTTOM && xpos >= FREQ_LEFT && xpos <= FREQ_RIGHT);
    wire spectrum_grid =
        ((xpos == 10'd176 || xpos == 10'd280 || xpos == 10'd384 ||
          xpos == 10'd488) && ypos >= FREQ_TOP && ypos <= FREQ_BOTTOM) ||
        ((ypos == FREQ_TOP || ypos == 10'd296 || ypos == 10'd356) &&
         xpos >= FREQ_LEFT && xpos <= FREQ_RIGHT);
    wire time_labels =
        label_pixel(xpos, ypos, 10'd72, 10'd8, LABEL_TIME, 4'd4) ||
        label_pixel(xpos, ypos, 10'd8, 10'd24, LABEL_ADC, 4'd9) ||
        label_pixel(xpos, ypos, 10'd30, 10'd44, LABEL_4095, 4'd4) ||
        label_pixel(xpos, ypos, 10'd30, 10'd108, LABEL_2048, 4'd4) ||
        label_pixel(xpos, ypos, 10'd52, 10'd172, LABEL_0, 4'd1) ||
        label_pixel(xpos, ypos, 10'd72, 10'd180, LABEL_0, 4'd1) ||
        label_pixel(xpos, ypos, 10'd200, 10'd180, LABEL_16, 4'd2) ||
        label_pixel(xpos, ypos, 10'd328, 10'd180, LABEL_32, 4'd2) ||
        label_pixel(xpos, ypos, 10'd456, 10'd180, LABEL_48, 4'd2) ||
        label_pixel(xpos, ypos, 10'd572, 10'd180, LABEL_63, 4'd2) ||
        label_pixel(xpos, ypos, 10'd544, 10'd192, LABEL_MS, 4'd2);
    wire spectrum_labels =
        label_pixel(xpos, ypos, 10'd72, 10'd212, LABEL_FREQ, 4'd4) ||
        label_pixel(xpos, ypos, 10'd4, 10'd221, LABEL_REL_MAG, 4'd7) ||
        label_pixel(xpos, ypos, 10'd30, 10'd234, LABEL_180, 4'd3) ||
        label_pixel(xpos, ypos, 10'd30, 10'd294, LABEL_120, 4'd3) ||
        label_pixel(xpos, ypos, 10'd34, 10'd354, LABEL_60, 4'd2) ||
        label_pixel(xpos, ypos, 10'd52, 10'd410, LABEL_0, 4'd1) ||
        label_pixel(xpos, ypos, 10'd68, 10'd420, LABEL_0, 4'd1) ||
        label_pixel(xpos, ypos, 10'd170, 10'd420, LABEL_100, 4'd3) ||
        label_pixel(xpos, ypos, 10'd274, 10'd420, LABEL_200, 4'd3) ||
        label_pixel(xpos, ypos, 10'd378, 10'd420, LABEL_300, 4'd3) ||
        label_pixel(xpos, ypos, 10'd482, 10'd420, LABEL_400, 4'd3) ||
        label_pixel(xpos, ypos, 10'd586, 10'd420, LABEL_500, 4'd3) ||
        label_pixel(xpos, ypos, 10'd544, 10'd438, LABEL_HZ, 4'd2);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_div <= 0;
            x_cnt <= 0;
            y_cnt <= 0;
        end else begin
            pixel_div <= pixel_div + 1'b1;
            if (pixel_tick) begin
                x_cnt <= line_end ? 10'd0 : x_cnt + 1'b1;
                if (frame_end)
                    y_cnt <= 0;
                else if (line_end)
                    y_cnt <= y_cnt + 1'b1;
            end
        end
    end

    localparam [9:0] DVD_WIDTH = 102, DVD_HEIGHT = 64;
    localparam [9:0] DVD_MAX_X = 640 - DVD_WIDTH, DVD_MAX_Y = 480 - DVD_HEIGHT;
    localparam [9:0] DVD_STEP_X = 4, DVD_STEP_Y = 7;
    reg [9:0] dvd_left, dvd_top;
    reg dvd_right, dvd_down;
    reg [2:0] dvd_color;
    wire dvd_hit_x = dvd_right ? dvd_left >= DVD_MAX_X - DVD_STEP_X :
                                dvd_left <= DVD_STEP_X;
    wire dvd_hit_y = dvd_down ? dvd_top >= DVD_MAX_Y - DVD_STEP_Y :
                               dvd_top <= DVD_STEP_Y;

    // Updating only in blanking prevents the image from tearing within a frame.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dvd_left <= 10'd420;
            dvd_top <= 10'd100;
            dvd_right <= 1'b0;
            dvd_down <= 1'b1;
            dvd_color <= 0;
        end else if (pixel_tick && frame_end) begin
            if (dvd_hit_x) begin
                dvd_left <= dvd_right ? DVD_MAX_X : 10'd0;
                dvd_right <= !dvd_right;
            end else
                dvd_left <= dvd_right ? dvd_left + DVD_STEP_X : dvd_left - DVD_STEP_X;
            if (dvd_hit_y) begin
                dvd_top <= dvd_down ? DVD_MAX_Y : 10'd0;
                dvd_down <= !dvd_down;
            end else
                dvd_top <= dvd_down ? dvd_top + DVD_STEP_Y : dvd_top - DVD_STEP_Y;  
            if (dvd_hit_x || dvd_hit_y)
                dvd_color <= dvd_color == 5 ? 3'd0 : dvd_color + 1'b1;
        end
    end

    function [16:0] dvd_row;
        input [2:0] glyph_y;
        begin
            case (glyph_y)
                0: dvd_row = {5'b11110, 1'b0, 5'b10001, 1'b0, 5'b11110};
                1, 2, 3: dvd_row = {5'b10001, 1'b0, 5'b10001, 1'b0, 5'b10001};
                4: dvd_row = {5'b10001, 1'b0, 5'b01010, 1'b0, 5'b10001};
                5: dvd_row = {5'b10001, 1'b0, 5'b00100, 1'b0, 5'b10001};
                6: dvd_row = {5'b11110, 1'b0, 5'b00100, 1'b0, 5'b11110};
                default: dvd_row = 0;
            endcase
        end
    endfunction

    wire [9:0] dvd_x = xpos - dvd_left, dvd_y = ypos - dvd_top;
    wire [9:0] glyph_x = dvd_x / 10'd6;
    wire [9:0] glyph_y = dvd_y / 10'd6;
    wire [16:0] glyph_bits = dvd_row(glyph_y[2:0]);
    wire dvd_text = dvd_x < DVD_WIDTH && dvd_y < 42 && glyph_bits[16 - glyph_x];
    wire [9:0] disc_dx = dvd_x < 51 ? 10'd51 - dvd_x : dvd_x - 10'd51;
    reg dvd_disc;
    // Exact integer spans of 1600 <= dx^2 + 64*dy^2 <= 2304, without multipliers.
    always @* begin
        case (dvd_y)
            49, 61: dvd_disc = disc_dx == 0;
            50, 60: dvd_disc = disc_dx <= 26;
            51, 59: dvd_disc = disc_dx >= 24 && disc_dx <= 35;
            52, 58: dvd_disc = disc_dx >= 32 && disc_dx <= 41;
            53, 57: dvd_disc = disc_dx >= 37 && disc_dx <= 45;
            54, 56: dvd_disc = disc_dx >= 40 && disc_dx <= 47;
            55: dvd_disc = disc_dx >= 40 && disc_dx <= 48;
            default: dvd_disc = 1'b0;
        endcase
    end
    reg [11:0] dvd_rgb;
    always @* begin
        case (dvd_color)
            0: dvd_rgb = 12'h0FF;
            1: dvd_rgb = 12'hF80;
            2: dvd_rgb = 12'hF0F;
            3: dvd_rgb = 12'h0F0;
            4: dvd_rgb = 12'hFF0;
            default: dvd_rgb = 12'hFFF;
        endcase
    end

    // Sync and RGB use the same pixel coordinates and register latency.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hsync <= 1'b0;
            vsync <= 1'b0;
            {R, G, B} <= 12'h000;
        end else if (pixel_tick) begin
            hsync <= x_cnt >= 10'd96;
            vsync <= y_cnt >= 10'd2;
            if (video_active && game_active)
                {R, G, B} <= game_pixel;
            else if (video_active && spectrum_active) begin
                if (time_labels || spectrum_labels)
                    {R, G, B} <= 12'hFFF;
                else if (time_trace)
                    {R, G, B} <= 12'h0FF;
                else if (spectrum_bar)
                    {R, G, B} <= 12'h0F0;
                else if (time_axis || spectrum_axis)
                    {R, G, B} <= 12'h888;
                else if (time_grid || spectrum_grid)
                    {R, G, B} <= 12'h333;
                else
                    {R, G, B} <= 12'h000;
            end
            else if (video_active && dvd_x < DVD_WIDTH && dvd_y < DVD_HEIGHT &&
                !game_active &&
                (dvd_text || dvd_disc))
                {R, G, B} <= dvd_rgb;
            else
                {R, G, B} <= 12'h000;
        end
    end
endmodule
