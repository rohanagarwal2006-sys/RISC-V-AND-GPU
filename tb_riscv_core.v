`timescale 1ns/1ps
module tb_riscv_core;
    reg clk = 0;
    reg rst = 1;

    riscv_core dut (.clk(clk), .rst(rst));

    // clock: period 10 ns
    always #5 clk = ~clk;

    initial begin
        #12 rst = 0;      // hold reset through the first clock edge, then release
        #80;              // enough time for the 4 instructions to finish

        $display("x1=%0d  x2=%0d  x3=%0d  x5=%0d",
                 dut.u_rf.regs[1], dut.u_rf.regs[2],
                 dut.u_rf.regs[3], dut.u_rf.regs[5]);

        if (dut.u_rf.regs[1] == 5  &&
            dut.u_rf.regs[2] == 10 &&
            dut.u_rf.regs[3] == 15 &&
            dut.u_rf.regs[5] == 5)
            $display("PASS");
        else
            $display("FAIL");

        $stop;
    end
endmodule