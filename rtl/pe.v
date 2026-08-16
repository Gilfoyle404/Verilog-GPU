// pe.v
// Single processing element (PE) of a systolic array.
//
// Each cycle (while enabled) the PE:
//   1. Multiplies its two inputs and accumulates the product locally.
//   2. Registers each input and forwards it to its neighbours next cycle
//      (a_in -> a_out feeds the PE to the right, b_in -> b_out feeds the
//      PE below), which is what gives the array its "systolic" data flow.
`timescale 1ns / 1ps

module pe #(
    parameter DATA_WIDTH = 8,          // width of each streamed operand
    parameter ACC_WIDTH  = 32          // width of the local accumulator
) (
    input  wire                          clk,
    input  wire                          rst,   // synchronous, active-high
    input  wire                          en,    // shift/accumulate enable
    input  wire signed [DATA_WIDTH-1:0]  a_in,  // operand arriving from the left
    input  wire signed [DATA_WIDTH-1:0]  b_in,  // operand arriving from above
    output reg  signed [DATA_WIDTH-1:0]  a_out, // operand forwarded to the right
    output reg  signed [DATA_WIDTH-1:0]  b_out, // operand forwarded downward
    output reg  signed [ACC_WIDTH-1:0]   acc    // running dot-product result
);

    always @(posedge clk) begin
        if (rst) begin
            a_out <= {DATA_WIDTH{1'b0}};
            b_out <= {DATA_WIDTH{1'b0}};
            acc   <= {ACC_WIDTH{1'b0}};
        end else if (en) begin
            a_out <= a_in;
            b_out <= b_in;
            acc   <= acc + (a_in * b_in);
        end
    end

endmodule
