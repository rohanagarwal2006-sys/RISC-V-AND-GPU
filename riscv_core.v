module riscv_core (
    input             clk,
    input             rst,
    // instruction side
    output reg [31:0] pc,
    input      [31:0] instr,
    // data side
    output     [31:0] dmem_addr,
    output     [31:0] dmem_wdata,
    output            dmem_we,
    input      [31:0] dmem_rdata
);
    // ---------------- fields of the instruction ----------------
    wire [6:0] opcode   = instr[6:0];
    wire [4:0] rd_num   = instr[11:7];
    wire [2:0] funct3   = instr[14:12];
    wire [4:0] rs1_num  = instr[19:15];
    wire [4:0] rs2_num  = instr[24:20];
    wire       funct7_5 = instr[30];

    // ---------------- control signals ----------------
    wire       reg_write, alu_src_b, mem_write, branch, jump, jalr;
    wire [1:0] wb_sel, alu_op;
    wire [2:0] imm_sel;

    control u_ctrl (
        .opcode(opcode),
        .reg_write(reg_write), .alu_src_b(alu_src_b), .mem_write(mem_write),
        .branch(branch), .jump(jump), .jalr(jalr),
        .wb_sel(wb_sel), .imm_sel(imm_sel), .alu_op(alu_op)
    );

    // ---------------- datapath ----------------
    wire [31:0] imm, rd1, rd2, alu_b, alu_y;
    wire [3:0]  alu_ctrl;
    reg  [31:0] wb_data;
    wire        br_taken;

    immgen u_imm (.instr(instr), .imm_sel(imm_sel), .imm(imm));

    regfile u_rf (
        .clk(clk), .we(reg_write),
        .rs1(rs1_num), .rs2(rs2_num), .rd(rd_num),
        .wd(wb_data),
        .rd1(rd1), .rd2(rd2)
    );

    assign alu_b = alu_src_b ? imm : rd2;

    alu_control u_ac (
        .alu_op(alu_op), .funct3(funct3), .funct7_5(funct7_5), .ctrl(alu_ctrl)
    );

    alu u_alu (.a(rd1), .b(alu_b), .ctrl(alu_ctrl), .y(alu_y));

    branch_cmp u_bc (.a(rd1), .b(rd2), .funct3(funct3), .taken(br_taken));

    // ---------------- data memory interface ----------------
    assign dmem_addr  = alu_y;
    assign dmem_wdata = rd2;
    assign dmem_we    = mem_write;

    // ---------------- write-back ----------------
    wire [31:0] pc_plus4 = pc + 32'd4;

    always @* begin
        case (wb_sel)
            2'd1:    wb_data = dmem_rdata;   // lw
            2'd2:    wb_data = pc_plus4;     // jal / jalr (return address)
            default: wb_data = alu_y;        // ALU result
        endcase
    end

    // ---------------- next PC ----------------
    wire [31:0] pc_target   = pc + imm;                   // branch / jal target
    wire [31:0] jalr_target = {alu_y[31:1], 1'b0};        // (rs1 + imm) with bit 0 cleared
    wire        take_jump   = jump | (branch & br_taken);

    wire [31:0] next_pc = jalr      ? jalr_target :
                          take_jump ? pc_target   :
                                      pc_plus4;

    always @(posedge clk)
        if (rst) pc <= 32'b0;
        else     pc <= next_pc;
endmodule