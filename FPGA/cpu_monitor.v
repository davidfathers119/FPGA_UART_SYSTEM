`timescale 1ns / 1ps
module cpu_monitor #(
    parameter TIMEOUT_CYCLES = 5000000,
    parameter STALE_CYCLES = 1000000000
)(
    input clk, rst_n, active,
    input rx_done,
    input [7:0] rx_data,
    input down_press, up_press,
    output reg [2:0] selected,
    output reg [195:0] values,
    output reg [6:0] valid
);
    localparam WAIT_START = 0, PAYLOAD = 1, CHECK_HIGH = 2,
               CHECK_LOW = 3, END_FRAME = 4;
    reg [2:0] state;
    reg [5:0] count;
    reg [2:0] row_pos;
    reg row_numeric;
    reg [7:0] checksum;
    reg [195:0] staging_values;
    reg [6:0] staging_valid;
    reg [22:0] timeout_count;
    reg [29:0] stale_count;
    wire is_digit = rx_data >= "0" && rx_data <= "9";
    wire is_missing = rx_data == "-";
    wire [3:0] high_hex = checksum[7:4];
    wire [3:0] low_hex = checksum[3:0];
    wire [7:0] expected_high = high_hex < 10 ? "0" + high_hex : "A" + high_hex - 10;
    wire [7:0] expected_low = low_hex < 10 ? "0" + low_hex : "A" + low_hex - 10;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            selected <= 0;
        end else if (!active) begin
            selected <= 0;
        end else if (down_press && !up_press) begin
            selected <= selected == 6 ? 0 : selected + 1'b1;
        end else if (up_press && !down_press) begin
            selected <= selected == 0 ? 6 : selected - 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            values <= 0;
            valid <= 0;
            state <= WAIT_START;
            count <= 0;
            row_pos <= 0;
            row_numeric <= 0;
            checksum <= 0;
            staging_values <= 0;
            staging_valid <= 0;
            timeout_count <= 0;
            stale_count <= 0;
        end else if (!active) begin
            values <= 0;
            valid <= 0;
            state <= WAIT_START;
            count <= 0;
            row_pos <= 0;
            row_numeric <= 0;
            checksum <= 0;
            staging_values <= 0;
            staging_valid <= 0;
            timeout_count <= 0;
            stale_count <= 0;
        end else begin
          if (stale_count < STALE_CYCLES - 1)
              stale_count <= stale_count + 1'b1;
          else
              valid <= 0;
          if (rx_done) begin
            timeout_count <= 0;
            if (rx_data == "@") begin
                state <= PAYLOAD;
                count <= 0;
                row_pos <= 0;
                checksum <= 0;
                staging_values <= 0;
                staging_valid <= 0;
            end else case (state)
                PAYLOAD: begin
                    if (!(is_digit || is_missing) ||
                        (row_pos != 0 && is_digit != row_numeric)) begin
                        state <= WAIT_START;
                        valid <= 0;
                    end else begin
                        if (row_pos == 0)
                            row_numeric <= is_digit;
                        staging_values <= {staging_values[191:0], is_digit ? rx_data[3:0] : 4'd0};
                        checksum <= checksum ^ rx_data;
                        if (row_pos == 6) begin
                            staging_valid <= {staging_valid[5:0], row_numeric};
                            row_pos <= 0;
                        end else
                            row_pos <= row_pos + 1'b1;
                        if (count == 48)
                            state <= CHECK_HIGH;
                        else
                            count <= count + 1'b1;
                    end
                end
                CHECK_HIGH: begin
                    state <= rx_data == expected_high ? CHECK_LOW : WAIT_START;
                    if (rx_data != expected_high) valid <= 0;
                end
                CHECK_LOW: begin
                    state <= rx_data == expected_low ? END_FRAME : WAIT_START;
                    if (rx_data != expected_low) valid <= 0;
                end
                END_FRAME: begin
                    if (rx_data == "#") begin
                        values <= staging_values;
                        valid <= staging_valid;
                        stale_count <= 0;
                    end else valid <= 0;
                    state <= WAIT_START;
                end
                default: state <= WAIT_START;
            endcase
        end else if (state != WAIT_START) begin
            if (timeout_count == TIMEOUT_CYCLES - 1) begin
                state <= WAIT_START;
                timeout_count <= 0;
                valid <= 0;
            end else
                timeout_count <= timeout_count + 1'b1;
          end
        end
    end
endmodule

module cpu_button #(
    parameter DEBOUNCE_CYCLES = 1000000
)(
    input clk, rst_n, pin,
    output reg pressed
);
    (* ASYNC_REG = "TRUE" *) reg meta, sync_pin;
    reg level;
    reg [19:0] count;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            meta <= 0;
            sync_pin <= 0;
            level <= 0;
            count <= 0;
            pressed <= 0;
        end else begin
            meta <= pin;
            sync_pin <= meta;
            pressed <= 0;
            if (sync_pin == level)
                count <= 0;
            else if (count == DEBOUNCE_CYCLES - 1) begin
                level <= sync_pin;
                count <= 0;
                pressed <= sync_pin;
            end else
                count <= count + 1'b1;
        end
    end
endmodule
