`timescale 1ns / 1ps
module adc_spectrum_tb;
    reg clk = 0, rst_n = 0, active = 0, sample_strobe = 0;
    reg [11:0] sample = 0;
    wire [255:0] spectrum_heights;
    wire [767:0] waveform_samples;
    integer i;
    integer sample_value;
    real wave_value;

    adc_spectrum #(.SAMPLE_INTERVAL_CYCLES(1)) dut(
        .clk(clk), .rst_n(rst_n), .active(active),
        .sample(sample), .sample_strobe(sample_strobe),
        .spectrum_heights(spectrum_heights), .waveform_samples(waveform_samples)
    );
    always #5 clk = ~clk;

    task push_sample;
        input [11:0] value;
        begin
            @(negedge clk);
            sample = value;
            sample_strobe = 1;
            @(negedge clk);
            sample_strobe = 0;
        end
    endtask

    task wait_for_bin;
        input [7:0] expected_minimum;
        integer timeout;
        begin
            timeout = 0;
            while (spectrum_heights[31:24] < expected_minimum && timeout < 2000) begin
                @(negedge clk);
                timeout = timeout + 1;
            end
            if (spectrum_heights[31:24] < expected_minimum)
                $fatal(1, "Expected FFT peak at bin 4, got height %0d",
                    spectrum_heights[31:24]);
        end
    endtask

    task wait_for_frame;
        integer timeout;
        begin
            timeout = 0;
            while (dut.state != dut.CAPTURE && timeout < 2000) begin
                @(negedge clk);
                timeout = timeout + 1;
            end
            if (dut.state != dut.CAPTURE)
                $fatal(1, "FFT frame did not complete");
        end
    endtask

    initial begin
        #20;
        rst_n = 1;
        active = 1;

        for (i = 0; i < 64; i = i + 1)
            push_sample(12'd2048);
        wait_for_frame;
        if (spectrum_heights !== 0)
            $fatal(1, "Mean subtraction should remove a constant input");
        for (i = 0; i < 64; i = i + 1)
            if (waveform_samples[i * 12 +: 12] !== 12'd2048)
                $fatal(1, "Time-domain frame lost sample %0d", i);

        for (i = 0; i < 64; i = i + 1) begin
            wave_value = 700.0 * $sin(2.0 * 3.141592653589793 * 4.0 * i / 64.0);
            sample_value = 2048 + $rtoi(wave_value);
            push_sample(sample_value[11:0]);
        end
        wait_for_bin(8'd100);
        if (spectrum_heights[23:16] >= spectrum_heights[31:24] ||
            spectrum_heights[39:32] >= spectrum_heights[31:24])
            $fatal(1, "Expected the dominant peak at FFT bin 4");
        if (waveform_samples[4 * 12 +: 12] !== 12'd2748)
            $fatal(1, "Time-domain frame did not retain the captured waveform");
        $display("PASS: DC removal and 64-point FFT bin detection");
        $finish;
    end

    initial begin
        #200000;
        $fatal(1, "FFT spectrum test timeout");
    end
endmodule
