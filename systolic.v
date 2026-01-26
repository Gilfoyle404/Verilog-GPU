module systolic(
input [31:0] in_left,in_top,
output reg [31:0] out_right,out_bottom,
input clk,rst,
output reg[63:0] result
);

wire[63:0] product;
always @(posedge rst or posedge clk) begin
	if(rst) begin
		result<=64'd0;
		out_right<=32'd0;
		out_bottom<=32'd0;
	end else begin
		result<=result+product;
		out_right <= in_left;
		out_bottom<= in_north;
	end
end

assign product = in_top * in_west;

endmodule

module sys_array(
input[31:0] in_left0,in_left1,in_left2,in_left3,in_top0,in_top1,in_top2,in_top3,
output reg done,
input clk,reset
);

localparam integer N=4;

wire [31:0] left_in [0:N-1];
wire [31:0] top_in [0:N-1];

assign left_in[0] = in_left0;
assign left_in[1] = in_left1;
assign left_in[2] = in_left2;
assign left_in[3] = in_left3;

assign top_in[0] = in_top0;
assign top_in[1] = in_top1;
assign top_in[2] = in_top2;
assign top_in[3] = in_top3;

wire









