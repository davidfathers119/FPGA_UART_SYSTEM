`timescale 1ns / 1ps
module adc_monitor #(
    parameter BIT_CYCLES = 2604,
    parameter UPDATE_CYCLES = 10000000
)(
    input clk, rst_n, active,
    input [11:0] sample,
    input sample_valid,
    output reg tx,
    output reg [7:0] leds
);
    localparam BIT_WIDTH = BIT_CYCLES > 1 ? $clog2(BIT_CYCLES) : 1;
    localparam UPDATE_WIDTH = UPDATE_CYCLES > 1 ? $clog2(UPDATE_CYCLES) : 1;
    reg [BIT_WIDTH-1:0] bit_count;
    reg [UPDATE_WIDTH-1:0] update_count;
    reg [6:0] bits_left;
    reg [69:0] shift_bits;

    function [7:0] hex_ascii;
        input [3:0] value;
        begin
            hex_ascii = value < 10 ? "0" + value : "A" + value - 10;
        end
    endfunction

    wire [7:0] digit2 = hex_ascii(sample[11:8]);
    wire [7:0] digit1 = hex_ascii(sample[7:4]);
    wire [7:0] digit0 = hex_ascii(sample[3:0]);
    wire [7:0] checksum = digit2 ^ digit1 ^ digit0;
    wire [69:0] frame = {1'b1, 8'h23, 1'b0,
                         1'b1, hex_ascii(checksum[3:0]), 1'b0,
                         1'b1, hex_ascii(checksum[7:4]), 1'b0,
                         1'b1, digit0, 1'b0,
                         1'b1, digit1, 1'b0,
                         1'b1, digit2, 1'b0,
                         1'b1, 8'h40, 1'b0};

    always @* begin
        leds = 0;
        if (active && sample_valid) begin
            leds[0] = sample >= 12'd1;
            leds[1] = sample >= 12'd513;
            leds[2] = sample >= 12'd1025;
            leds[3] = sample >= 12'd1537;
            leds[4] = sample >= 12'd2049;
            leds[5] = sample >= 12'd2561;
            leds[6] = sample >= 12'd3073;
            leds[7] = sample >= 12'd3585;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx <= 1;
            bit_count <= 0;
            update_count <= 0;
            bits_left <= 0;
            shift_bits <= 0;
        end else if (!active) begin
            tx <= 1;
            bit_count <= 0;
            update_count <= 0;
            bits_left <= 0;
            shift_bits <= 0;
        end else begin
            if (update_count != 0)
                update_count <= update_count - 1'b1;
            if (bits_left != 0) begin
                if (bit_count == 0) begin
                    bit_count <= BIT_CYCLES - 1;
                    if (bits_left == 1) begin
                        tx <= 1;
                        bits_left <= 0;
                    end else begin
                        tx <= shift_bits[0];
                        shift_bits <= shift_bits >> 1;
                        bits_left <= bits_left - 1'b1;
                    end
                end else
                    bit_count <= bit_count - 1'b1;
            end else if (sample_valid && update_count == 0) begin
                tx <= frame[0];
                shift_bits <= frame >> 1;
                bits_left <= 70;
                bit_count <= BIT_CYCLES - 1;
                update_count <= UPDATE_CYCLES - 1;
            end
        end
    end
endmodule

module adc_vaux1 #(
    parameter TIMEOUT_CYCLES = 10000000
)(
    input clk, rst_n,
    input vaux_p, vaux_n,
    output reg [11:0] sample,
    output reg valid,
    output reg sample_strobe
);
    wire [4:0] channel;
    wire eoc, drdy;
    wire [15:0] drp_data;
    localparam TIMEOUT_WIDTH = TIMEOUT_CYCLES > 1 ? $clog2(TIMEOUT_CYCLES) : 1;
    reg [TIMEOUT_WIDTH-1:0] timeout_count;

    XADC #(
        .INIT_40(16'h0000), .INIT_41(16'h2ef0), .INIT_42(16'h0400),
        .INIT_48(16'h4701), .INIT_49(16'h0002),
        .INIT_4A(16'h0000), .INIT_4B(16'h0000),
        .INIT_4C(16'h0000), .INIT_4D(16'h0000),
        .INIT_4E(16'h0000), .INIT_4F(16'h0000)
    ) u_xadc (
        .DCLK(clk), .RESET(!rst_n), .DADDR(7'h11),
        .DEN(eoc && channel == 5'h11), .DWE(1'b0), .DI(16'd0),
        .DO(drp_data), .DRDY(drdy), .EOC(eoc), .CHANNEL(channel),
        .VAUXP({14'd0, vaux_p, 1'b0}), .VAUXN({14'd0, vaux_n, 1'b0}),
        .VP(1'b0), .VN(1'b0), .CONVST(1'b0), .CONVSTCLK(1'b0),
        .ALM(), .BUSY(), .EOS(), .JTAGBUSY(), .JTAGLOCKED(),
        .JTAGMODIFIED(), .OT(), .MUXADDR()
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sample <= 0;
            valid <= 0;
            sample_strobe <= 0;
            timeout_count <= 0;
        end else begin
            sample_strobe <= 0;
            if (drdy) begin
                sample <= drp_data[15:4];
                valid <= 1;
                sample_strobe <= 1;
                timeout_count <= 0;
            end else if (valid) begin
                if (timeout_count == TIMEOUT_CYCLES - 1) begin
                    valid <= 0;
                    timeout_count <= 0;
                end else
                    timeout_count <= timeout_count + 1'b1;
            end
        end
    end
endmodule
