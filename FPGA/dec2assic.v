module dec2assic (datain,dataout);
  input [3:0] datain;
  output reg [7:0] dataout;

	always@ (datain)begin  // ASSIC 0~F to Dec 0~15 
		case (datain)
			4'b0000 : dataout = 8'b0011_0000;
			4'b0001 : dataout = 8'b0011_0001;
			4'b0010 : dataout = 8'b0011_0010;
			4'b0011 : dataout = 8'b0011_0011;
			4'b0100 : dataout = 8'b0011_0100;
			4'b0101 : dataout = 8'b0011_0101;
			4'b0110 : dataout = 8'b0011_0110;
			4'b0111 : dataout = 8'b0011_0111;
			4'b1000 : dataout = 8'b0011_1000;
			4'b1001 : dataout = 8'b0011_1001;
			4'b1010 : dataout = 8'b0100_0001;
			4'b1011 : dataout = 8'b0100_0010;
			4'b1100 : dataout = 8'b0100_0011;
			4'b1101 : dataout = 8'b0100_0100;
			4'b1110 : dataout = 8'b0100_0101;
			4'b1111 : dataout = 8'b0100_0110;
			
			default : dataout  = 8'b0000_0000;
		endcase
	end
endmodule