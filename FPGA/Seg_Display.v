module Seg_Display(
		input Scan_clk,
		input clk,
		input rtsn,
		input [15:0] Data,
		input HexMode,
		input [3:0] Mode, // Left group: Mode000; right group: decimal or hexadecimal Data.
		input CpuMode,
		input [2:0] CpuIndex,
		input [27:0] CpuData,
		input CpuValid,
		input [1:0] Effect,
		input [5:0] SweepIndex,
		output reg [7:0] Seg7_show,
		output  [7:0] seg_data_0,
		output  [7:0] seg_data_1
	);

	reg [2:0] state ;
	reg [4:0] number;
	reg effect_active;
	reg [7:0] effect_segments;
	reg decimal_point;
	wire [7:0] decoded_segments;
	
	reg [3:0] Number3 ;
	reg [3:0] Number2 ;
	reg [3:0] Number1 ;
	reg [3:0] Number0 ;

	always@(posedge Scan_clk or negedge rtsn)begin
		if(!rtsn) begin
			Seg7_show <= 8'b11111111;
			state <= 0;
			number <= 0;
			effect_active <= 1'b0;
			effect_segments <= 8'd0;
			decimal_point <= 1'b0;
		end else begin
			state <= state + 1'b1;
			decimal_point <= 1'b0;
			effect_active <= Effect != 2'd0;
			case (Effect)
				2'd1: effect_segments <= (state == (3'd7 - SweepIndex[5:3])) ?
				                              (8'b00000001 << SweepIndex[2:0]) : 8'd0;
				2'd2: effect_segments <= 8'hff;
				default: effect_segments <= 8'd0;
			endcase
			case(state)
				4'd0:
					begin
						Seg7_show <= 8'b1000_0000;
						number <= {1'b0,Number0};
					end
				4'd1:
					begin
						Seg7_show <= 8'b0100_0000;
						number <= {1'b0,Number1};
					end	
				4'd2:	
					begin
						Seg7_show <= 8'b0010_0000;
						number <= {1'b0,Number2};
					end	
				4'd3:	
					begin
						Seg7_show <= 8'b0001_0000;
						number <= {1'b0,Number3};
					end	
				4'd4:
					begin
						Seg7_show <= 8'b0000_1000;
						number <= 5'd0;
					end
				4'd5:
					begin
						Seg7_show <= 8'b0000_0100;
						number <= 5'd0;
					end	
				4'd6:	
					begin
						Seg7_show <= 8'b000_0010;
						number <= 5'd0;
					end	
				4'd7:	
					begin
						Seg7_show <= 8'b000_0001;
						number <= {1'b0,Mode};
					end		
				default:
					begin
						Seg7_show <= 8'b11111111;
						number <= 0;
					end	
			endcase
			if (CpuMode) begin
				if (state == 7)
					number <= {2'b0, CpuIndex} + 1'b1;
				else if (!CpuValid) begin
					case (state)
						2: number <= 5'd16;
						1: number <= 5'd17;
						0: number <= 5'd18;
						default: number <= 5'd19;
					endcase
				end else begin
					number <= {1'b0, CpuData[state * 4 +: 4]};
					if ((CpuIndex == 0 || CpuIndex == 2) && state == 1)
						decimal_point <= 1'b1;
					else if (CpuIndex == 1 && state == 2)
						decimal_point <= 1'b1;
					else if (CpuIndex == 6 && (state == 6 || state == 4 || state == 2))
						decimal_point <= 1'b1;
				end
			end
		end
	end
	
	always @* begin
		if (HexMode) begin
			Number3 = Data[15:12];
			Number2 = Data[11:8];
			Number1 = Data[7:4];
			Number0 = Data[3:0];
		end else begin
			Number3 = (Data/1000)%10;
			Number2 = (Data/100)%10;
			Number1 = (Data/10)%10;
			Number0 = Data%10;
		end
	end	
	
	hex_seg7 u2(
		.hex(number),
		.seg_data(decoded_segments)
	);
	assign seg_data_0 = effect_active ? effect_segments : (decoded_segments | {decimal_point, 7'd0});
	assign seg_data_1 = seg_data_0;
	
endmodule	