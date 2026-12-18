module assic2dec (datain,dataout);
  input [7:0] datain;
  output reg [3:0] dataout;

	always@ (datain)begin  // ASSIC 0~F to Dec 0~15 
		case (datain)
			8'b0011_0000 : dataout  = 4'b0000;
			8'b0011_0001 : dataout  = 4'b0001;
			8'b0011_0010 : dataout  = 4'b0010;
			8'b0011_0011 : dataout  = 4'b0011;
			8'b0011_0100 : dataout  = 4'b0100;
			8'b0011_0101 : dataout  = 4'b0101;
			8'b0011_0110 : dataout  = 4'b0110;
			8'b0011_0111 : dataout  = 4'b0111;
			8'b0011_1000 : dataout  = 4'b1000;
			8'b0011_1001 : dataout  = 4'b1001;
			8'b0100_0001 : dataout  = 4'b1010;
			8'b0100_0010 : dataout  = 4'b1011;
			8'b0100_0011 : dataout  = 4'b1100;
			8'b0100_0100 : dataout  = 4'b1101;
			8'b0100_0101 : dataout  = 4'b1110;
			8'b0100_0110 : dataout  = 4'b1111;
	
			default : dataout  = 4'b0000;
		endcase
	end
endmodule