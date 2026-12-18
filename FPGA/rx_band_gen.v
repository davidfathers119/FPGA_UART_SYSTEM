`timescale 1ns / 1ps
module rx_band_gen(
    input clk,
    input rst,
    input band_sig,
    output reg clk_bps
    );
    
    parameter SYS_RATE = 100000000;
    parameter BAND_RATE = 38400;
    parameter CNT_BAND = (SYS_RATE + BAND_RATE / 2) / BAND_RATE;
    parameter HALF_CNT_BAND = CNT_BAND / 2;
    
    reg [$clog2(CNT_BAND)-1:0]cnt_bps;
    always @( posedge clk or posedge rst )
        if( rst )
			begin
				cnt_bps <= HALF_CNT_BAND;
				clk_bps <= 1'b0;
			end
        else if( !band_sig )
			begin
				cnt_bps <= HALF_CNT_BAND;
				clk_bps <= 1'b0;
			end
        else if( cnt_bps == CNT_BAND - 1 )
			begin
				cnt_bps <= 0;
				clk_bps <= 1'b1;
			end
        else 
			begin
				cnt_bps <= cnt_bps + 1'b1;
				clk_bps <= 1'b0;
			end    
endmodule
