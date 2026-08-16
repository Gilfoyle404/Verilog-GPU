// tb_systolic_array.v
// Self-checking testbench for `systolic_array`.
//
// For an N x N systolic multiplier, row i of A must reach the array delayed
// by i cycles, and column j of B delayed by j cycles, so that A[i][k] and
// B[k][j] meet at PE(i,j) on the same edge. This testbench performs that
// skewing itself (see the combinational block that builds a_in_flat /
// b_in_flat from the free-running `cycle` counter), runs a fixed sanity
// case (A * I = A) followed by several randomized cases, and compares every
// PE's accumulator against a golden model computed with plain integer math.
`timescale 1ns / 1ps

module tb_systolic_array;

    localparam N          = 4;
    localparam DATA_WIDTH = 8;
    localparam ACC_WIDTH  = 32;
    localparam NUM_TRIALS = 5;
    localparam RUN_CYCLES = 3 * N; // generous margin over the 2N-1 cycles actually needed

    reg clk;
    reg rst;
    reg en;
    integer cycle;

    reg signed [N*DATA_WIDTH-1:0]  a_in_flat;
    reg signed [N*DATA_WIDTH-1:0]  b_in_flat;
    wire signed [N*N*ACC_WIDTH-1:0] acc_flat;

    reg signed [DATA_WIDTH-1:0] A [0:N-1][0:N-1];
    reg signed [DATA_WIDTH-1:0] B [0:N-1][0:N-1];
    integer                     expected [0:N-1][0:N-1];
    reg signed [ACC_WIDTH-1:0]  actual;

    integer trial, i, j, k, errors;
    integer gi, gj; // loop variables private to the input-skewing block below

    systolic_array #(
        .N          (N),
        .DATA_WIDTH (DATA_WIDTH),
        .ACC_WIDTH  (ACC_WIDTH)
    ) dut (
        .clk       (clk),
        .rst       (rst),
        .en        (en),
        .a_in_flat (a_in_flat),
        .b_in_flat (b_in_flat),
        .acc_flat  (acc_flat)
    );

    // Free-running cycle counter used to time the skewed input streams.
    // Resets with the array so every trial starts its skew from cycle 0.
    always @(posedge clk) begin
        if (rst)
            cycle <= 0;
        else if (en)
            cycle <= cycle + 1;
    end

    // Build the skewed input buses for the current cycle: row i (of A) and
    // column j (of B) only present real data while cycle-i (resp. cycle-j)
    // indexes within [0, N); every other cycle they present zero, which is
    // harmless for the accumulator (adds 0) and is what creates the delay.
    always @(*) begin
        for (gi = 0; gi < N; gi = gi + 1) begin
            if (cycle >= gi && (cycle - gi) < N)
                a_in_flat[(gi+1)*DATA_WIDTH-1 -: DATA_WIDTH] = A[gi][cycle-gi];
            else
                a_in_flat[(gi+1)*DATA_WIDTH-1 -: DATA_WIDTH] = {DATA_WIDTH{1'b0}};
        end
        for (gj = 0; gj < N; gj = gj + 1) begin
            if (cycle >= gj && (cycle - gj) < N)
                b_in_flat[(gj+1)*DATA_WIDTH-1 -: DATA_WIDTH] = B[cycle-gj][gj];
            else
                b_in_flat[(gj+1)*DATA_WIDTH-1 -: DATA_WIDTH] = {DATA_WIDTH{1'b0}};
        end
    end

    always #5 clk = ~clk;

    initial begin
        $dumpfile("sim/tb_systolic_array.vcd");
        $dumpvars(0, tb_systolic_array);

        clk    = 0;
        rst    = 1;
        en     = 0;
        errors = 0;

        repeat (2) @(posedge clk);

        for (trial = 0; trial < NUM_TRIALS; trial = trial + 1) begin
            // Reset the array (and cycle counter) before every trial. The
            // #1 delays keep these testbench-driven transitions from racing
            // against the DUT's own posedge-triggered always blocks, which
            // sample rst/en at the same simulation instant as this edge.
            @(posedge clk);
            #1 rst = 1;
            en = 0;
            @(posedge clk);
            #1 rst = 0;

            // Trial 0 is a fixed, easy-to-verify-by-hand case: A * I = A.
            // The remaining trials use small signed random operands.
            for (i = 0; i < N; i = i + 1) begin
                for (j = 0; j < N; j = j + 1) begin
                    if (trial == 0) begin
                        A[i][j] = i * N + j + 1;   // 1..16
                        B[i][j] = (i == j) ? 1 : 0; // identity matrix
                    end else begin
                        A[i][j] = ($random % 16);
                        B[i][j] = ($random % 16);
                    end
                end
            end

            // Golden model: plain integer matrix multiply.
            for (i = 0; i < N; i = i + 1) begin
                for (j = 0; j < N; j = j + 1) begin
                    expected[i][j] = 0;
                    for (k = 0; k < N; k = k + 1)
                        expected[i][j] = expected[i][j] + A[i][k] * B[k][j];
                end
            end

            en = 1;
            repeat (RUN_CYCLES) @(posedge clk);
            #1 en = 0;

            for (i = 0; i < N; i = i + 1) begin
                for (j = 0; j < N; j = j + 1) begin
                    actual = acc_flat[(i*N+j+1)*ACC_WIDTH-1 -: ACC_WIDTH];
                    if (actual !== expected[i][j]) begin
                        errors = errors + 1;
                        $display("FAIL trial=%0d C[%0d][%0d]: got=%0d expected=%0d",
                                  trial, i, j, actual, expected[i][j]);
                    end
                end
            end
            $display("Trial %0d complete (N=%0d, %0d mismatches so far).", trial, N, errors);
        end

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("%0d MISMATCHES - TEST FAILED", errors);

        $finish;
    end

endmodule
