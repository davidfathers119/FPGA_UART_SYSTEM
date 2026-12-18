`timescale 1ns / 1ps
module uart_demo(
    input clk,
    input rst_n,
    input PC_Uart_rxd,
    input XADC_AUX_v_p,
    input XADC_AUX_v_n,
    input [7:0] dip_pin,
    input [4:0] btn_pin,
    output PC_Uart_txd,
    output [15:0] led_pin,
    output [7:0] seg_cs,
    output [7:0] seg_data_1,
    output [7:0] seg_data_0,
    output vga_hs_pin,
    output vga_vs_pin,
    output [3:0] vga_R_Data_pin,
    output [3:0] vga_G_Data_pin,
    output [3:0] vga_B_Data_pin
    );

    (* ASYNC_REG = "TRUE" *) reg rx_meta, rx_sync;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end else begin
            rx_meta <= PC_Uart_rxd;
            rx_sync <= rx_meta;
        end

    wire [7:0] rx_data;
    wire rx_done;
    wire return_to_idle = rx_done && (rx_data == 8'h00 || rx_data == 8'hf0);
    reg [7:0] displayed_data;
    localparam [2:0] IDLE = 3'd0, LED_TEST = 3'd1, SEG_TEST = 3'd2,
                     CPU_MONITOR = 3'd4, ADC_MONITOR = 3'd5, GAME1 = 3'd6,
                     GAME2 = 3'd7;
    reg [2:0] mode;
    reg [15:0] seg_test_data;
    localparam [1:0] SEG_READY = 2'd0, SEG_SWEEP = 2'd1,
                     SEG_COUNTDOWN = 2'd2, SEG_FLASH = 2'd3;
    reg [1:0] seg_effect;
    reg [25:0] seg_timer;
    reg [5:0] sweep_index;
    reg [1:0] flash_phase;
    wire countdown_tick = mode == SEG_TEST && seg_effect == SEG_COUNTDOWN &&
                          seg_timer == 26'd9999999;
    reg [3:0] hex_digit;
    reg hex_valid;
    reg [7:0] led_state;
    reg [7:0] chase_state;
    reg chase_reverse;
    reg [29:0] chase_period, chase_count;
    reg [29:0] requested_period;
    wire chase_command = rx_done && mode == LED_TEST &&
                         ((rx_data >= 8'h20 && rx_data <= 8'h29) || rx_data == 8'h30);
    wire reverse_command = rx_done && mode == LED_TEST && rx_data == 8'h2a;
    wire [7:0] adc_leds;
    assign led_pin = mode == ADC_MONITOR ? {8'd0, adc_leds} : {chase_state, led_state};

    always @* begin
        hex_valid = 1'b1;
        if (rx_data >= 8'h30 && rx_data <= 8'h39)
            hex_digit = rx_data - 8'h30;
        else if (rx_data >= 8'h41 && rx_data <= 8'h46)
            hex_digit = rx_data - 8'h41 + 4'd10;
        else if (rx_data >= 8'h61 && rx_data <= 8'h66)
            hex_digit = rx_data - 8'h61 + 4'd10;
        else begin
            hex_digit = 4'd0;
            hex_valid = 1'b0;
        end
    end

    // At 100 MHz these periods are the intervals between adjacent LEDs.
    always @* begin
        case (rx_data)
            8'h21: requested_period = 30'd1000000000; // 10 s
            8'h22: requested_period = 30'd500000000;  // 5 s
            8'h23: requested_period = 30'd300000000;  // 3 s
            8'h24: requested_period = 30'd100000000;  // 1 s
            8'h25: requested_period = 30'd50000000;   // 0.5 s
            8'h26: requested_period = 30'd10000000;   // 0.1 s
            8'h27: requested_period = 30'd5000000;    // 0.05 s
            8'h28: requested_period = 30'd1000000;    // 0.01 s
            8'h29: requested_period = 30'd500000;     // 0.005 s
            8'h30: requested_period = 30'd100000;     // 0.001 s
            default: requested_period = 30'd0;
        endcase
    end

    rx_top receiver(
        .clk(clk),
        .rst(~rst_n),
        .rx_pin_in(rx_sync),
        .rx_data(rx_data),
        .rx_done_sig(rx_done)
    );

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            mode <= IDLE;
            displayed_data <= 8'd0;
            led_state <= 8'd0;
            seg_test_data <= 16'd0;
        end else begin
            if (rx_done) begin
                displayed_data <= rx_data == 8'hf0 ? 8'd0 : rx_data;
                if (return_to_idle) begin
                    mode <= IDLE;
                    led_state <= 8'd0;
                    seg_test_data <= 16'd0;
                end else
                    case (mode)
                        IDLE: begin
                            led_state <= 8'd0;
                            if (rx_data == 8'h01)
                                mode <= LED_TEST;
                            else if (rx_data == 8'h02) begin
                                mode <= SEG_TEST;
                                seg_test_data <= 16'd0;
                            end else if (rx_data == 8'h04)
                                mode <= CPU_MONITOR;
                            else if (rx_data == 8'h05)
                                mode <= ADC_MONITOR;
                            else if (rx_data == 8'h06)
                                mode <= GAME1;
                            else if (rx_data == 8'h07)
                                mode <= GAME2;
                        end
                        LED_TEST: begin
                            // 0x10..0x17 toggle LED0..LED7 respectively.
                            if (rx_data >= 8'h10 && rx_data <= 8'h17)
                                led_state[rx_data[2:0]] <= ~led_state[rx_data[2:0]];
                        end
                        SEG_TEST: begin
                            if (seg_effect == SEG_READY && hex_valid)
                                seg_test_data <= {seg_test_data[11:0], hex_digit};
                        end
                        CPU_MONITOR, ADC_MONITOR, GAME1, GAME2: begin
                        end
                        default: begin
                            mode <= IDLE;
                            led_state <= 8'd0;
                        end
                    endcase
            end
            if (countdown_tick && !return_to_idle)
                seg_test_data <= seg_test_data - 1'b1;
            if (mode == SEG_TEST && seg_effect == SEG_FLASH &&
                flash_phase == 2'd3 && seg_timer == 26'd49999999 &&
                !return_to_idle)
                seg_test_data <= 16'd0;
        end

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            seg_effect <= SEG_READY;
            seg_timer <= 26'd0;
            sweep_index <= 6'd0;
            flash_phase <= 2'd0;
        end else if (mode != SEG_TEST || return_to_idle) begin
            seg_effect <= SEG_READY;
            seg_timer <= 26'd0;
            sweep_index <= 6'd0;
            flash_phase <= 2'd0;
        end else begin
            case (seg_effect)
                SEG_READY: begin
                    seg_timer <= 26'd0;
                    if (rx_done && rx_data == 8'ha1) begin
                        sweep_index <= 6'd0;
                        seg_effect <= SEG_SWEEP;
                    end else if (rx_done && rx_data == 8'ha2) begin
                        if (seg_test_data == 0) begin
                            flash_phase <= 2'd0;
                            seg_effect <= SEG_FLASH;
                        end else
                            seg_effect <= SEG_COUNTDOWN;
                    end
                end
                SEG_SWEEP: begin
                    if (seg_timer == 26'd19999999) begin
                        seg_timer <= 26'd0;
                        if (sweep_index == 6'd63) begin
                            flash_phase <= 2'd0;
                            seg_effect <= SEG_FLASH;
                        end else
                            sweep_index <= sweep_index + 1'b1;
                    end else
                        seg_timer <= seg_timer + 1'b1;
                end
                SEG_COUNTDOWN: begin
                    if (countdown_tick) begin
                        seg_timer <= 26'd0;
                        if (seg_test_data == 16'd1) begin
                            flash_phase <= 2'd0;
                            seg_effect <= SEG_FLASH;
                        end
                    end else
                        seg_timer <= seg_timer + 1'b1;
                end
                SEG_FLASH: begin
                    if (seg_timer == 26'd49999999) begin
                        seg_timer <= 26'd0;
                        if (flash_phase == 2'd3)
                            seg_effect <= SEG_READY;
                        else
                            flash_phase <= flash_phase + 1'b1;
                    end else
                        seg_timer <= seg_timer + 1'b1;
                end
                default: seg_effect <= SEG_READY;
            endcase
        end

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            chase_state <= 8'd0;
            chase_reverse <= 1'b0;
            chase_period <= 30'd0;
            chase_count <= 30'd0;
        end else if (mode == IDLE && rx_done && rx_data == 8'h01) begin
            chase_state <= 8'b00000001;
            chase_reverse <= 1'b0;
            chase_period <= 30'd0;
            chase_count <= 30'd0;
        end else if (mode != LED_TEST || return_to_idle) begin
            chase_state <= 8'd0;
            chase_reverse <= 1'b0;
            chase_period <= 30'd0;
            chase_count <= 30'd0;
        end else begin
            if (reverse_command)
                chase_reverse <= ~chase_reverse;
            if (chase_command) begin
                // Pause retains the lit LED; selecting a speed restarts its interval.
                chase_period <= requested_period;
                chase_count <= 30'd0;
            end else if (chase_period != 30'd0) begin
                if (chase_count == chase_period - 1'b1) begin
                    chase_count <= 30'd0;
                    // A reversal received on a step also applies to that step.
                    if (chase_reverse ^ reverse_command)
                        chase_state <= {chase_state[0], chase_state[7:1]};
                    else
                        chase_state <= {chase_state[6:0], chase_state[7]};
                end else
                    chase_count <= chase_count + 1'b1;
            end
        end

    wire [11:0] adc_sample;
    wire adc_valid;
    wire adc_sample_strobe;
    wire [255:0] spectrum_heights;
    wire [767:0] waveform_samples;
    adc_vaux1 u_adc_input(
        .clk(clk), .rst_n(rst_n), .vaux_p(XADC_AUX_v_p), .vaux_n(XADC_AUX_v_n),
        .sample(adc_sample), .valid(adc_valid), .sample_strobe(adc_sample_strobe)
    );
    adc_monitor u_adc_monitor(
        .clk(clk), .rst_n(rst_n), .active(mode == ADC_MONITOR && !return_to_idle),
        .sample(adc_sample), .sample_valid(adc_valid), .tx(PC_Uart_txd), .leds(adc_leds)
    );
    adc_spectrum u_adc_spectrum(
        .clk(clk), .rst_n(rst_n), .active(mode == ADC_MONITOR && !return_to_idle),
        .sample(adc_sample), .sample_strobe(adc_sample_strobe),
        .spectrum_heights(spectrum_heights), .waveform_samples(waveform_samples)
    );

    wire down_press, up_press, left_press, right_press, rotate_press;
    cpu_button u_down_button(.clk(clk), .rst_n(rst_n), .pin(btn_pin[1]), .pressed(down_press));
    cpu_button u_up_button(.clk(clk), .rst_n(rst_n), .pin(btn_pin[4]), .pressed(up_press));
    cpu_button u_right_button(.clk(clk), .rst_n(rst_n), .pin(btn_pin[0]), .pressed(right_press));
    cpu_button u_rotate_button(.clk(clk), .rst_n(rst_n), .pin(btn_pin[2]), .pressed(rotate_press));
    cpu_button u_left_button(.clk(clk), .rst_n(rst_n), .pin(btn_pin[3]), .pressed(left_press));

    wire [2:0] cpu_selected;
    wire [195:0] cpu_values;
    wire [6:0] cpu_valid;
    cpu_monitor u_cpu_monitor(
        .clk(clk), .rst_n(rst_n), .active(mode == CPU_MONITOR && !return_to_idle),
        .rx_done(rx_done), .rx_data(rx_data), .down_press(down_press), .up_press(up_press),
        .selected(cpu_selected), .values(cpu_values), .valid(cpu_valid)
    );

    wire [139:0] game_board;
    wire [15:0] game_piece;
    wire signed [5:0] game_piece_x;
    wire [3:0] game_piece_y;
    wire [2:0] game_next_type;
    wire [9:0] game_score;
    wire game_running, game_over;
    wire [13:0] game_hidden_rows;
    wire game_piece_visible;
    wire [9:0] game_x, game_y;
    wire [11:0] game_pixel;
    game1_tetris u_game1(
        .clk(clk), .rst_n(rst_n), .active(mode == GAME1 && !return_to_idle),
        .start_press(up_press), .left_press(left_press), .right_press(right_press),
        .rotate_press(rotate_press), .drop_press(down_press),
        .board(game_board), .piece(game_piece), .piece_x(game_piece_x), .piece_y(game_piece_y),
        .next_type(game_next_type), .score(game_score), .running(game_running), .game_over(game_over),
        .hidden_rows(game_hidden_rows), .piece_visible(game_piece_visible)
    );
    game1_display u_game1_display(
        .clk(clk), .rst_n(rst_n), .x(game_x), .y(game_y), .board(game_board), .piece(game_piece),
        .piece_x(game_piece_x), .piece_y(game_piece_y), .next_type(game_next_type),
        .score(game_score), .running(game_running), .game_over(game_over),
        .hidden_rows(game_hidden_rows), .piece_visible(game_piece_visible), .pixel(game_pixel)
    );

    wire [8:0] game2_map_addr;
    wire [2:0] game2_tile;
    wire [4:0] pac_x, pac_y, ghost0_x, ghost0_y, ghost1_x, ghost1_y;
    wire [4:0] ghost2_x, ghost2_y, ghost3_x, ghost3_y;
    wire [1:0] pac_direction;
    wire [7:0] game2_eaten;
    wire game2_started, game2_over, game2_won, game2_map_ready;
    wire [1:0] game2_power;
    wire [2:0] game2_power_seconds;
    wire [1:0] game2_lives;
    wire game2_respawn_protected;
    wire [3:0] game2_ghost_alive;
    wire [11:0] game2_pixel;
    game2_pacman u_game2(
        .clk(clk), .rst_n(rst_n), .active(mode == GAME2 && !return_to_idle),
        .up_press(up_press), .down_press(down_press), .left_press(left_press),
        .right_press(right_press), .restart_press(rotate_press),
        .display_addr(game2_map_addr), .display_tile(game2_tile),
        .pac_x(pac_x), .pac_y(pac_y),
        .ghost0_x(ghost0_x), .ghost0_y(ghost0_y), .ghost1_x(ghost1_x), .ghost1_y(ghost1_y),
        .ghost2_x(ghost2_x), .ghost2_y(ghost2_y), .ghost3_x(ghost3_x), .ghost3_y(ghost3_y),
        .direction(pac_direction), .eaten(game2_eaten), .started(game2_started),
        .game_over(game2_over), .won(game2_won), .power(game2_power),
        .power_seconds(game2_power_seconds),
        .lives(game2_lives), .respawn_protected(game2_respawn_protected),
        .ghost_alive(game2_ghost_alive), .map_ready(game2_map_ready)
    );
    game2_display u_game2_display(
        .clk(clk), .rst_n(rst_n), .x(game_x), .y(game_y), .map_addr(game2_map_addr),
        .tile(game2_tile), .pac_x(pac_x), .pac_y(pac_y),
        .ghost0_x(ghost0_x), .ghost0_y(ghost0_y), .ghost1_x(ghost1_x), .ghost1_y(ghost1_y),
        .ghost2_x(ghost2_x), .ghost2_y(ghost2_y), .ghost3_x(ghost3_x), .ghost3_y(ghost3_y),
        .direction(pac_direction), .started(game2_started), .game_over(game2_over),
        .won(game2_won), .map_ready(game2_map_ready), .power(game2_power),
        .eaten(game2_eaten), .power_seconds(game2_power_seconds),
        .lives(game2_lives), .respawn_protected(game2_respawn_protected),
        .ghost_alive(game2_ghost_alive), .pixel(game2_pixel)
    );

    vga_standby u_vga_standby(
        .clk(clk),
        .rst_n(rst_n),
        .game_active(mode == GAME1 || mode == GAME2),
        .game_pixel(mode == GAME2 ? game2_pixel : game_pixel),
        .spectrum_active(mode == ADC_MONITOR && !return_to_idle),
        .spectrum_heights(spectrum_heights), .waveform_samples(waveform_samples),
        .game_x(game_x),
        .game_y(game_y),
        .hsync(vga_hs_pin),
        .vsync(vga_vs_pin),
        .R(vga_R_Data_pin),
        .G(vga_G_Data_pin),
        .B(vga_B_Data_pin)
    );

    wire clkout_1kHZ;
    Divider_Clock u_Divider_Clock(
        .clkin(clk),
        .rst_n(rst_n),
        .clkout_1K(clkout_1kHZ)
    );

    Seg_Display u_Seg_Display(
        .Scan_clk(clkout_1kHZ),
        .clk(clkout_1kHZ),
        .rtsn(rst_n),
        .Data(mode == SEG_TEST ? seg_test_data : {8'd0, displayed_data}),
        .HexMode(mode == SEG_TEST),
        .Mode({1'b0, mode}),
        .CpuMode(mode == CPU_MONITOR),
        .CpuIndex(cpu_selected),
        .CpuData(cpu_values[195 - cpu_selected * 28 -: 28]),
        .CpuValid(cpu_valid[6 - cpu_selected]),
        .Effect(seg_effect == SEG_SWEEP ? 2'd1 :
                seg_effect == SEG_FLASH ? (flash_phase[0] ? 2'd3 : 2'd2) : 2'd0),
        .SweepIndex(sweep_index),
        .Seg7_show(seg_cs),
        .seg_data_0(seg_data_0),
        .seg_data_1(seg_data_1)
    );
endmodule
