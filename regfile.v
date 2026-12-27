module regfile (
    input         clk,
    input         we,            // 1 = write this cycle
    input  [4:0]  rs1, rs2, rd,  // which registers to read / write
    input  [31:0] wd,            // data to write
    output [31:0] rd1, rd2       // the two values read out
);
    reg [31:0] regs [0:31];
    integer i;
    initial for (i = 0; i < 32; i = i + 1) regs[i] = 32'b0;

    // reading: x0 always gives 0
    assign rd1 = (rs1 == 5'd0) ? 32'b0 : regs[rs1];
    assign rd2 = (rs2 == 5'd0) ? 32'b0 : regs[rs2];

    // writing: only on clock edge, never into x0
    always @(posedge clk)
        if (we && rd != 5'd0) regs[rd] <= wd;
endmodule
