// systolic_array.v
// Parameterized N x N output-stationary systolic array built from `pe` cells.
//
// Architecture
// ------------
// Matrix A feeds in from the left, one row per array row; matrix B feeds in
// from the top, one column per array column. Row i of A must be pre-skewed
// by i cycles and column j of B must be pre-skewed by j cycles before being
// presented to this module (see tb/tb_systolic_array.v for an example
// driver) so that A[i][k] and B[k][j] arrive at PE(i,j) on the same clock
// edge for every k. Each PE multiplies its two inputs, adds the product to
// a local accumulator, and forwards its inputs to its right/bottom neighbor
// on the next cycle. After enough cycles have elapsed, PE(i,j).acc holds
// C[i][j] = sum_k A[i][k] * B[k][j].
//
// Ports use flattened buses (rather than unpacked array ports) so the
// module stays portable across simulators/synthesis tools:
//   a_in_flat[(i+1)*DATA_WIDTH-1 -: DATA_WIDTH] = row i's current input
//   b_in_flat[(j+1)*DATA_WIDTH-1 -: DATA_WIDTH] = column j's current input
//   acc_flat[(i*N+j+1)*ACC_WIDTH-1 -: ACC_WIDTH] = C[i][j]
`timescale 1ns / 1ps

module systolic_array #(
    parameter N          = 4,   // array is N x N processing elements
    parameter DATA_WIDTH = 8,
    parameter ACC_WIDTH  = 32
) (
    input  wire                                clk,
    input  wire                                rst,
    input  wire                                en,
    input  wire signed [N*DATA_WIDTH-1:0]      a_in_flat,
    input  wire signed [N*DATA_WIDTH-1:0]      b_in_flat,
    output wire signed [N*N*ACC_WIDTH-1:0]     acc_flat
);

    // Internal mesh: a_wire[row][col] carries the A operand into PE(row,col);
    // column N holds the (unused) rightmost outputs. Likewise b_wire[row][col]
    // carries the B operand into PE(row,col); row N holds the bottommost
    // (unused) outputs.
    wire signed [DATA_WIDTH-1:0] a_wire [0:N-1][0:N];
    wire signed [DATA_WIDTH-1:0] b_wire [0:N][0:N-1];
    wire signed [ACC_WIDTH-1:0]  acc_wire [0:N-1][0:N-1];

    genvar r, c;
    generate
        for (r = 0; r < N; r = r + 1) begin : g_row
            assign a_wire[r][0] = a_in_flat[(r+1)*DATA_WIDTH-1 -: DATA_WIDTH];
        end
        for (c = 0; c < N; c = c + 1) begin : g_col
            assign b_wire[0][c] = b_in_flat[(c+1)*DATA_WIDTH-1 -: DATA_WIDTH];
        end

        for (r = 0; r < N; r = r + 1) begin : g_pe_row
            for (c = 0; c < N; c = c + 1) begin : g_pe_col
                pe #(
                    .DATA_WIDTH (DATA_WIDTH),
                    .ACC_WIDTH  (ACC_WIDTH)
                ) u_pe (
                    .clk   (clk),
                    .rst   (rst),
                    .en    (en),
                    .a_in  (a_wire[r][c]),
                    .b_in  (b_wire[r][c]),
                    .a_out (a_wire[r][c+1]),
                    .b_out (b_wire[r+1][c]),
                    .acc   (acc_wire[r][c])
                );

                assign acc_flat[(r*N+c+1)*ACC_WIDTH-1 -: ACC_WIDTH] = acc_wire[r][c];
            end
        end
    endgenerate

endmodule
