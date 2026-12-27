`timescale 1ns/1ps
module tb_soc;
    reg clk = 0;
    reg rst = 1;

            soc_top #(.HEX_FILE("cpu_test.hex")) dut (.clk(clk), .rst(rst), .buttons(4'b0000));
    always #5 clk = ~clk;                       // 10 ns clock

    integer errors = 0;
    integer cycles = 0;

    task check_mem(input integer word, input [31:0] expected);
        begin
            if (dut.u_dmem.mem[word] !== expected) begin
                $display("FAIL: mem[%0d] (address 0x%0h) = %h, expected %h",
                         word, word*4, dut.u_dmem.mem[word], expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        #12 rst = 0;

        // run until the CPU reaches the halt loop (jal x0, 0 = 0000006F), or give up
        while (dut.u_imem.instr !== 32'h0000006F && cycles < 2000) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        repeat (3) @(posedge clk);

        if (cycles >= 2000) begin
            $display("FAIL: timeout, halt loop never reached (pc = %h)", dut.u_cpu.pc);
            errors = errors + 1;
        end

        check_mem(0,  32'd2);            // add
        check_mem(1,  32'd8);            // sub
        check_mem(2,  32'd5);            // and
        check_mem(3,  32'hFFFFFFFD);     // or
        check_mem(4,  32'hFFFFFFF8);     // xor
        check_mem(5,  32'd80);           // slli
        check_mem(6,  32'd15);           // srli
        check_mem(7,  32'hFFFFFFFE);     // srai
        check_mem(8,  32'd1);            // slt
        check_mem(9,  32'd0);            // sltu
        check_mem(10, 32'd1);            // slti
        check_mem(11, 32'hFFFFFFFC);     // addi with negative immediate
        check_mem(12, 32'd55);           // loop sum 1..10
        check_mem(13, 32'd6);            // not-taken branches fell through
        check_mem(14, 32'd0);            // taken branches skipped their poison
        check_mem(15, 32'd9);            // jal/jalr: function ran
        check_mem(16, 32'd1);            // jal/jalr: returned to the right place
        check_mem(17, 32'h108);          // return address
        check_mem(18, 32'd82);           // lw + lw + add
        check_mem(19, 32'd1);            // lw with negative offset
        check_mem(20, 32'd0);            // x0 stayed zero

        if (errors == 0) $display("PASS: all checks passed (%0d cycles)", cycles);
        else             $display("FAILED: %0d error(s)", errors);
        $stop;
    end
endmodule