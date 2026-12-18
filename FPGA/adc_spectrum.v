`timescale 1ns / 1ps
module adc_spectrum #(
    parameter SAMPLE_INTERVAL_CYCLES = 100000
)(
    input clk,
    input rst_n,
    input active,
    input [11:0] sample,
    input sample_strobe,
    output reg [255:0] spectrum_heights,
    output reg [767:0] waveform_samples
);
    localparam TIMER_WIDTH = SAMPLE_INTERVAL_CYCLES > 1 ?
                             $clog2(SAMPLE_INTERVAL_CYCLES) : 1;
    localparam [3:0] CAPTURE = 4'd0, LOAD = 4'd1, FFT_ADDRESS = 4'd2,
                     FFT_READ = 4'd3, FFT_MULTIPLY = 4'd4,
                     FFT_CALCULATE = 4'd5, FFT_WRITE_A = 4'd6,
                     FFT_WRITE_B = 4'd7, OUTPUT_READ = 4'd8,
                     OUTPUT_SCALE = 4'd9, OUTPUT_WRITE = 4'd10,
                     OUTPUT_ABS = 4'd11, OUTPUT_MAGNITUDE = 4'd12,
                     OUTPUT_LIMIT = 4'd13;

    reg [3:0] state;
    reg [TIMER_WIDTH-1:0] sample_interval_count;
    reg [5:0] sample_index, load_index, output_bin;
    reg [17:0] sample_sum;
    reg [11:0] sample_average;
    reg [255:0] pending_heights;
    reg [767:0] pending_waveform_samples;
    reg [2:0] stage;
    reg [6:0] group_base;
    reg [5:0] butterfly_index;
    reg [5:0] fft_addr_a, fft_addr_b;
    reg signed [19:0] saved_a_real, saved_a_imag;
    reg signed [19:0] saved_b_real, saved_b_imag;
    reg signed [15:0] saved_twiddle_real, saved_twiddle_imag;
    reg signed [35:0] product_real_real, product_imag_imag;
    reg signed [35:0] product_imag_real, product_real_imag;
    reg signed [19:0] result_a_real, result_a_imag;
    reg signed [19:0] result_b_real, result_b_imag;
    reg signed [19:0] saved_output_real, saved_output_imag;
    reg [19:0] saved_abs_real, saved_abs_imag;
    reg [19:0] saved_output_larger, saved_output_smaller;
    reg [20:0] saved_output_magnitude;
    reg [5:0] saved_output_bin;
    reg [7:0] computed_height;
    reg [11:0] sample_buffer [0:63];
    reg signed [19:0] real_buffer [0:63];
    reg signed [19:0] imag_buffer [0:63];

    wire [17:0] sample_sum_next = sample_sum + {6'd0, sample};
    wire [12:0] centered_sample =
        $signed({1'b0, sample_buffer[load_index]}) -
        $signed({1'b0, sample_average});
    wire [5:0] reversed_load_index = {
        load_index[0], load_index[1], load_index[2],
        load_index[3], load_index[4], load_index[5]
    };

    wire [6:0] fft_group_size = 7'd1 << (stage + 1'b1);
    wire [5:0] fft_half_size = 6'd1 << stage;
    wire [6:0] fft_a_index = group_base + butterfly_index;
    wire [6:0] fft_b_index = fft_a_index + fft_half_size;
    wire [5:0] twiddle_index = butterfly_index << (5 - stage);

    wire [31:0] twiddle_pair;
    wire signed [15:0] twiddle_real = twiddle_pair[31:16];
    wire signed [15:0] twiddle_imag = twiddle_pair[15:0];
    wire signed [35:0] multiply_real_real = saved_b_real * saved_twiddle_real;
    wire signed [35:0] multiply_imag_imag = saved_b_imag * saved_twiddle_imag;
    wire signed [35:0] multiply_imag_real = saved_b_imag * saved_twiddle_real;
    wire signed [35:0] multiply_real_imag = saved_b_real * saved_twiddle_imag;
    wire signed [36:0] rotated_real_sum =
        {product_real_real[35], product_real_real} +
        {product_imag_imag[35], product_imag_imag};
    wire signed [36:0] rotated_imag_sum =
        {product_imag_real[35], product_imag_real} -
        {product_real_imag[35], product_real_imag};
    wire signed [19:0] rotated_real = rotated_real_sum >>> 15;
    wire signed [19:0] rotated_imag = rotated_imag_sum >>> 15;
    wire signed [19:0] next_a_real = saved_a_real + rotated_real;
    wire signed [19:0] next_a_imag = saved_a_imag + rotated_imag;
    wire signed [19:0] next_b_real = saved_a_real - rotated_real;
    wire signed [19:0] next_b_imag = saved_a_imag - rotated_imag;

    wire [19:0] output_abs_real = saved_output_real[19] ?
                                  -saved_output_real : saved_output_real;
    wire [19:0] output_abs_imag = saved_output_imag[19] ?
                                  -saved_output_imag : saved_output_imag;
    wire [19:0] output_larger = saved_abs_real >= saved_abs_imag ?
                                saved_abs_real : saved_abs_imag;
    wire [19:0] output_smaller = saved_abs_real >= saved_abs_imag ?
                                 saved_abs_imag : saved_abs_real;
    wire [20:0] output_magnitude =
        {1'b0, saved_output_larger} + {2'b0, saved_output_smaller[19:1]};
    wire [7:0] next_output_height = saved_output_magnitude > 21'd360 ?
                                    8'd180 : saved_output_magnitude[8:1];

    twiddle64_rom u_twiddle64_rom(
        .index(state == FFT_ADDRESS ? twiddle_index : 6'd0), .value(twiddle_pair)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= CAPTURE;
            sample_interval_count <= 0;
            sample_index <= 0;
            load_index <= 0;
            output_bin <= 1;
            sample_sum <= 0;
            sample_average <= 0;
            pending_heights <= 0;
            waveform_samples <= 0;
            stage <= 0;
            group_base <= 0;
            butterfly_index <= 0;
            fft_addr_a <= 0;
            fft_addr_b <= 0;
            saved_a_real <= 0;
            saved_a_imag <= 0;
            saved_b_real <= 0;
            saved_b_imag <= 0;
            saved_twiddle_real <= 0;
            saved_twiddle_imag <= 0;
            product_real_real <= 0;
            product_imag_imag <= 0;
            product_imag_real <= 0;
            product_real_imag <= 0;
            result_a_real <= 0;
            result_a_imag <= 0;
            result_b_real <= 0;
            result_b_imag <= 0;
            saved_output_real <= 0;
            saved_output_imag <= 0;
            saved_abs_real <= 0;
            saved_abs_imag <= 0;
            saved_output_larger <= 0;
            saved_output_smaller <= 0;
            saved_output_magnitude <= 0;
            saved_output_bin <= 0;
            computed_height <= 0;
            spectrum_heights <= 0;
        end else if (!active) begin
            state <= CAPTURE;
            sample_interval_count <= 0;
            sample_index <= 0;
            load_index <= 0;
            output_bin <= 1;
            sample_sum <= 0;
            sample_average <= 0;
            pending_heights <= 0;
            waveform_samples <= 0;
            stage <= 0;
            group_base <= 0;
            butterfly_index <= 0;
            fft_addr_a <= 0;
            fft_addr_b <= 0;
            saved_a_real <= 0;
            saved_a_imag <= 0;
            saved_b_real <= 0;
            saved_b_imag <= 0;
            saved_twiddle_real <= 0;
            saved_twiddle_imag <= 0;
            product_real_real <= 0;
            product_imag_imag <= 0;
            product_imag_real <= 0;
            product_real_imag <= 0;
            result_a_real <= 0;
            result_a_imag <= 0;
            result_b_real <= 0;
            result_b_imag <= 0;
            saved_output_real <= 0;
            saved_output_imag <= 0;
            saved_abs_real <= 0;
            saved_abs_imag <= 0;
            saved_output_larger <= 0;
            saved_output_smaller <= 0;
            saved_output_magnitude <= 0;
            saved_output_bin <= 0;
            computed_height <= 0;
            spectrum_heights <= 0;
        end else begin
            case (state)
                CAPTURE: begin
                    if (sample_interval_count != 0)
                        sample_interval_count <= sample_interval_count - 1'b1;
                    else if (sample_strobe) begin
                        sample_interval_count <= SAMPLE_INTERVAL_CYCLES - 1;
                        if (sample_index == 6'd63) begin
                            sample_average <= sample_sum_next[17:6];
                            sample_sum <= 0;
                            sample_index <= 0;
                            load_index <= 0;
                            state <= LOAD;
                        end else begin
                            sample_sum <= sample_sum_next;
                            sample_index <= sample_index + 1'b1;
                        end
                    end
                end
                LOAD: begin
                    if (load_index == 6'd63) begin
                        load_index <= 0;
                        stage <= 0;
                        group_base <= 0;
                        butterfly_index <= 0;
                        state <= FFT_ADDRESS;
                    end else
                        load_index <= load_index + 1'b1;
                end
                FFT_ADDRESS: begin
                    fft_addr_a <= fft_a_index[5:0];
                    fft_addr_b <= fft_b_index[5:0];
                    saved_twiddle_real <= twiddle_real;
                    saved_twiddle_imag <= twiddle_imag;
                    state <= FFT_READ;
                end
                FFT_READ: begin
                    saved_a_real <= real_buffer[fft_addr_a];
                    saved_a_imag <= imag_buffer[fft_addr_a];
                    saved_b_real <= real_buffer[fft_addr_b];
                    saved_b_imag <= imag_buffer[fft_addr_b];
                    state <= FFT_MULTIPLY;
                end
                FFT_MULTIPLY: begin
                    product_real_real <= multiply_real_real;
                    product_imag_imag <= multiply_imag_imag;
                    product_imag_real <= multiply_imag_real;
                    product_real_imag <= multiply_real_imag;
                    state <= FFT_CALCULATE;
                end
                FFT_CALCULATE: begin
                    result_a_real <= next_a_real;
                    result_a_imag <= next_a_imag;
                    result_b_real <= next_b_real;
                    result_b_imag <= next_b_imag;
                    state <= FFT_WRITE_A;
                end
                FFT_WRITE_A: state <= FFT_WRITE_B;
                FFT_WRITE_B: begin
                    if (butterfly_index + 1'b1 >= fft_half_size) begin
                        butterfly_index <= 0;
                        if (group_base + fft_group_size >= 7'd64) begin
                            group_base <= 0;
                            if (stage == 3'd5) begin
                                output_bin <= 1;
                                state <= OUTPUT_READ;
                            end else begin
                                stage <= stage + 1'b1;
                                state <= FFT_ADDRESS;
                            end
                        end else begin
                            group_base <= group_base + fft_group_size;
                            state <= FFT_ADDRESS;
                        end
                    end else begin
                        butterfly_index <= butterfly_index + 1'b1;
                        state <= FFT_ADDRESS;
                    end
                end
                OUTPUT_READ: begin
                    saved_output_real <= real_buffer[output_bin];
                    saved_output_imag <= imag_buffer[output_bin];
                    saved_output_bin <= output_bin;
                    state <= OUTPUT_ABS;
                end
                OUTPUT_ABS: begin
                    saved_abs_real <= output_abs_real;
                    saved_abs_imag <= output_abs_imag;
                    state <= OUTPUT_MAGNITUDE;
                end
                OUTPUT_MAGNITUDE: begin
                    saved_output_larger <= output_larger;
                    saved_output_smaller <= output_smaller;
                    state <= OUTPUT_SCALE;
                end
                OUTPUT_SCALE: begin
                    saved_output_magnitude <= output_magnitude;
                    state <= OUTPUT_LIMIT;
                end
                OUTPUT_LIMIT: begin
                    computed_height <= next_output_height;
                    state <= OUTPUT_WRITE;
                end
                OUTPUT_WRITE: begin
                    pending_heights[(saved_output_bin - 1'b1) * 8 +: 8] <=
                        computed_height;
                    if (saved_output_bin == 6'd32) begin
                        spectrum_heights <= {computed_height, pending_heights[247:0]};
                        waveform_samples <= pending_waveform_samples;
                        output_bin <= 1;
                        state <= CAPTURE;
                    end else begin
                        output_bin <= output_bin + 1'b1;
                        state <= OUTPUT_READ;
                    end
                end
                default: state <= CAPTURE;
            endcase
        end
    end

    always @(posedge clk) begin
        if (rst_n && active && state == CAPTURE &&
            sample_interval_count == 0 && sample_strobe) begin
            sample_buffer[sample_index] <= sample;
            pending_waveform_samples[sample_index * 12 +: 12] <= sample;
        end

        if (rst_n && active && state == LOAD) begin
            real_buffer[reversed_load_index] <=
                {{7{centered_sample[12]}}, centered_sample};
            imag_buffer[reversed_load_index] <= 0;
        end else if (rst_n && active && state == FFT_WRITE_A) begin
            real_buffer[fft_addr_a] <= result_a_real;
            imag_buffer[fft_addr_a] <= result_a_imag;
        end else if (rst_n && active && state == FFT_WRITE_B) begin
            real_buffer[fft_addr_b] <= result_b_real;
            imag_buffer[fft_addr_b] <= result_b_imag;
        end
    end
endmodule

module twiddle64_rom(
    input [5:0] index,
    output reg [31:0] value
);
    always @* begin
        case (index)
             0: value = { 16'sd32767, 16'sd0};
             1: value = { 16'sd32609, 16'sd3212};
             2: value = { 16'sd32137, 16'sd6393};
             3: value = { 16'sd31356, 16'sd9512};
             4: value = { 16'sd30273, 16'sd12539};
             5: value = { 16'sd28898, 16'sd15446};
             6: value = { 16'sd27245, 16'sd18204};
             7: value = { 16'sd25329, 16'sd20787};
             8: value = { 16'sd23170, 16'sd23170};
             9: value = { 16'sd20787, 16'sd25329};
            10: value = { 16'sd18204, 16'sd27245};
            11: value = { 16'sd15446, 16'sd28898};
            12: value = { 16'sd12539, 16'sd30273};
            13: value = { 16'sd9512, 16'sd31356};
            14: value = { 16'sd6393, 16'sd32137};
            15: value = { 16'sd3212, 16'sd32609};
            16: value = { 16'sd0, 16'sd32767};
            17: value = {-16'sd3212, 16'sd32609};
            18: value = {-16'sd6393, 16'sd32137};
            19: value = {-16'sd9512, 16'sd31356};
            20: value = {-16'sd12539, 16'sd30273};
            21: value = {-16'sd15446, 16'sd28898};
            22: value = {-16'sd18204, 16'sd27245};
            23: value = {-16'sd20787, 16'sd25329};
            24: value = {-16'sd23170, 16'sd23170};
            25: value = {-16'sd25329, 16'sd20787};
            26: value = {-16'sd27245, 16'sd18204};
            27: value = {-16'sd28898, 16'sd15446};
            28: value = {-16'sd30273, 16'sd12539};
            29: value = {-16'sd31356, 16'sd9512};
            30: value = {-16'sd32137, 16'sd6393};
            31: value = {-16'sd32609, 16'sd3212};
            32: value = {-16'sd32767, 16'sd0};
            default: value = {16'sd0, 16'sd0};
        endcase
    end
endmodule
