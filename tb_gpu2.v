`timescale 1ns/1ps
// Phase 6 testbench: rectangles, clear, busy flag, frame counter, buttons.
module tb_gpu2;
    reg        clk = 0;
    reg        rst = 1;
    reg  [3:0] buttons = 4'b0101;          // pretend the player holds two buttons

    // short frame period (200 clocks) so the frame counter test finishes quickly
    soc_top #(.HEX_FILE("gpu2_test.hex"), .FRAME_CYCLES(200))
        dut (.clk(clk), .rst(rst), .buttons(buttons));

    always #5 clk = ~clk;

    integer errors = 0;
    integer cycles = 0;
    integer x, y;
    reg [2:0] expected;

    // print the framebuffer as text
    task dump_frame;
        begin
            $display("---------------- frame (64 x 48) ----------------");
            for (y = 0; y < 48; y = y + 1) begin
                for (x = 0; x < 64; x = x + 1) begin
                    if (dut.u_gpu.fb[y*64 + x] == 3'd0) $write(".");
                    else                                $write("%0d", dut.u_gpu.fb[y*64 + x]);
                end
                $write("\n");
            end
            $display("-------------------------------------------------");
        end
    endtask

    task check_mem(input integer word, input [31:0] exp);
        begin
            if (dut.u_dmem.mem[word] !== exp) begin
                $display("FAIL: mem[%0d] = %0d, expected %0d", word, dut.u_dmem.mem[word], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        #12 rst = 0;
        while (dut.u_imem.instr !== 32'h0000006F && cycles < 20000) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        repeat (3) @(posedge clk);

        dump_frame;

        if (cycles >= 20000) begin
            $display("FAIL: timeout");
            errors = errors + 1;
        end

        // ---- every pixel of the final picture ----
        //   rectangle 1: x 5..14,  y 5..8    colour 3
        //   rectangle 2: x 60..63, y 44..47  colour 5  (clipped)
        //   everything else must be 0: the full-screen fill was cleared,
        //   the pixel command sent while busy was ignored, nothing wrapped around
        for (y = 0; y < 48; y = y + 1) begin
            for (x = 0; x < 64; x = x + 1) begin
                expected = 3'd0;
                if (x >= 5  && x <= 14 && y >= 5  && y <= 8)  expected = 3'd3;
                if (x >= 60 && x <= 63 && y >= 44 && y <= 47) expected = 3'd5;
                if (dut.u_gpu.fb[y*64 + x] !== expected) begin
                    $display("FAIL: pixel (%0d,%0d) = %0d, expected %0d",
                             x, y, dut.u_gpu.fb[y*64 + x], expected);
                    errors = errors + 1;
                end
            end
        end

        // ---- values the program saved ----
        if (dut.u_dmem.mem[2] !== dut.u_dmem.mem[1] + 32'd1) begin
            $display("FAIL: frame counter went %0d -> %0d, expected +1",
                     dut.u_dmem.mem[1], dut.u_dmem.mem[2]);
            errors = errors + 1;
        end
        check_mem(3, 32'd5);                             // buttons
        if (dut.u_dmem.mem[4] < 32'd2) begin             // polled at least twice
            $display("FAIL: poll count = %0d, expected at least 2", dut.u_dmem.mem[4]);
            errors = errors + 1;
        end
        check_mem(5, 32'd1);                             // busy right after the command

        $display("info: frame counter %0d -> %0d, polled %0d times",
                 dut.u_dmem.mem[1], dut.u_dmem.mem[2], dut.u_dmem.mem[4]);
        if (errors == 0) $display("PASS: Phase 6 GPU test passed (%0d cycles)", cycles);
        else             $display("FAILED: %0d error(s)", errors);
        $stop;
    end
endmodule