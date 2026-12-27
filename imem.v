module imem #(parameter HEX_FILE = "cpu_test.hex") (
    input  [31:0] addr,
    output [31:0] instr
);
    reg [31:0] mem [0:1023];
    integer i;
    initial begin
        for (i = 0; i < 1024; i = i + 1) mem[i] = 32'b0;
        $readmemh(HEX_FILE, mem);
    end
    assign instr = mem[addr[11:2]];
endmodule