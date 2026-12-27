// Top level: CPU + instruction memory + data memory + GPU.
// Data address map:  0x000-0x3FF RAM   0x400-0x7FF GPU registers
module soc_top #(
    parameter HEX_FILE     = "cpu_test.hex",
    parameter FRAME_CYCLES = 5000
) (
    input       clk,
    input       rst,
    input [3:0] buttons
);
    wire [31:0] pc, instr;
    wire [31:0] d_addr, d_wdata, d_rdata, ram_rdata, gpu_rdata;
    wire        d_we;

    // address decoder
    wire ram_sel = (d_addr[31:10] == 22'd0);     // 0x000 - 0x3FF
    wire gpu_sel = (d_addr[31:10] == 22'd1);     // 0x400 - 0x7FF

    riscv_core u_cpu (
        .clk(clk), .rst(rst),
        .pc(pc), .instr(instr),
        .dmem_addr(d_addr), .dmem_wdata(d_wdata), .dmem_we(d_we),
        .dmem_rdata(d_rdata)
    );

    imem #(.HEX_FILE(HEX_FILE)) u_imem (.addr(pc), .instr(instr));

    dmem u_dmem (
        .clk(clk), .we(d_we & ram_sel),
        .addr(d_addr), .wd(d_wdata), .rd(ram_rdata)
    );

    gpu #(.FRAME_CYCLES(FRAME_CYCLES)) u_gpu (
        .clk(clk), .rst(rst), .we(d_we & gpu_sel),
        .addr(d_addr), .wd(d_wdata), .rd(gpu_rdata),
        .buttons(buttons)
    );

    // what the CPU sees when it loads
    assign d_rdata = ram_sel ? ram_rdata :
                     gpu_sel ? gpu_rdata : 32'b0;
endmodule