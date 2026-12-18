`timescale 1ns / 1ps
// Copy adc_xadc_stimulus.txt to design.txt in the simulator's working directory.
module adc_vaux1_tb;
    reg clk = 0, rst_n = 0;
    wire [11:0] sample;
    wire valid, sample_strobe;
    adc_vaux1 #(.TIMEOUT_CYCLES(20000)) dut(.clk(clk), .rst_n(rst_n), .vaux_p(1'b0), .vaux_n(1'b0),
        .sample(sample), .valid(valid), .sample_strobe(sample_strobe));
    always #5 clk = ~clk;
    integer strobe_count = 0;
    always @(posedge clk)
        if (sample_strobe) strobe_count = strobe_count + 1;
    initial begin
        #100; rst_n = 1;
        #1500000;
        if (!valid || sample > 20) $fatal(1, "Expected zero volts: valid=%b sample=%d", valid, sample);
        #2000000;
        if (sample < 1950 || sample > 2140) $fatal(1, "Expected 0.5 V: sample=%d", sample);
        #2000000;
        if (sample < 4000) $fatal(1, "Expected near 1 V: sample=%d", sample);
        if (strobe_count == 0) $fatal(1, "No per-conversion sample strobe was generated");
        force dut.drdy = 0;
        repeat (20001) @(posedge clk);
        #1;
        if (valid) $fatal(1, "Stalled XADC conversion was not marked invalid");
        release dut.drdy;
        #200000;
        if (!valid || sample < 4000) $fatal(1, "XADC did not recover after the stall");
        $display("PASS: XADC model converts VAUX1 and detects/recover from stalled conversion");
        $finish;
    end
endmodule
