module top (
    input  wire       clk,
    input  wire       rst,
    input  wire       imem_we,
    input  wire [3:0] imem_waddr,
    input  wire [7:0] imem_wdata,
    output wire [7:0] result,
    output wire       zero_flag,
    output wire       halt_flag
);

    // IF Stage Signals
    wire [7:0] pc_current;
    wire [7:0] if_instr;
    wire       halt_if;

    // IF/ID Pipeline Register Outputs
    wire [7:0] id_pc;
    wire [7:0] id_instr;

    // ID Stage Signals
    wire [7:0] id_read_data1;
    wire [7:0] id_read_data2;
    wire [2:0] id_rd;
    wire [2:0] id_rs;
    wire [2:0] id_imm;
    wire       id_reg_write;
    wire       id_alu_src;
    wire [1:0] id_alu_ctrl;
    wire       id_halt;
    wire       id_jump;
    wire       id_beqz;

    // ID/EX Pipeline Register Outputs
    wire [7:0] ex_read_data1;
    wire [7:0] ex_read_data2;
    wire [2:0] ex_rd;
    wire [2:0] ex_imm;
    wire       ex_reg_write;
    wire       ex_alu_src;
    wire [1:0] ex_alu_ctrl;
    wire       ex_halt;

    // EX Stage Signals
    wire [7:0] ex_alu_a;
    wire [7:0] ex_alu_b;
    wire [7:0] ex_alu_result;
    wire       ex_zero;

    // Latched halt state (drives low-power clock-enable gating)
    reg halt_latched;
    wire halt_en = ~halt_latched;

    // EX-to-ID Data Forwarding (eliminates RAW stalls for both rs1/id_rd and rs2/id_rs)
    wire fwd_rs1 = ex_reg_write && (ex_rd != 3'b000) && (ex_rd == id_rd);
    wire fwd_rs2 = ex_reg_write && (ex_rd != 3'b000) && (ex_rd == id_rs);

    wire [7:0] id_op1 = fwd_rs1 ? ex_alu_result : id_read_data1;
    wire [7:0] id_op2 = fwd_rs2 ? ex_alu_result : id_read_data2;

    // Control hazard (JMP / BEQZ) and Halt flush logic
    wire       branch_taken  = (id_jump || (id_beqz && ex_zero)) && halt_en;
    wire [7:0] branch_target = id_pc + {5'b0, id_imm};
    wire       flush_halt    = ex_halt;
    wire       flush_if_id   = flush_halt || branch_taken;
    wire       stall_final   = 1'b0;

    // IF Stage
    pc pc_inst (
        .clk           (clk),
        .rst           (rst),
        .stall         (stall_final),
        .halt          (halt_if),
        .branch_taken  (branch_taken),
        .branch_target (branch_target),
        .pc_out        (pc_current)
    );

    instr_mem imem_inst (
        .clk   (clk),
        .rst   (rst),
        .we    (imem_we),
        .waddr (imem_waddr),
        .wdata (imem_wdata),
        .addr  (pc_current[3:0]),
        .instr (if_instr)
    );

    // IF/ID Pipeline Register
    if_id_reg if_id_inst (
        .clk       (clk),
        .rst       (rst),
        .en        (halt_en),
        .stall     (stall_final),
        .flush     (flush_if_id),
        .pc_in     (pc_current),
        .instr_in  (if_instr),
        .pc_out    (id_pc),
        .instr_out (id_instr)
    );

    // ID Stage
    control ctrl_inst (
        .instr     (id_instr),
        .reg_write (id_reg_write),
        .alu_src   (id_alu_src),
        .alu_ctrl  (id_alu_ctrl),
        .halt      (id_halt),
        .jump      (id_jump),
        .beqz      (id_beqz),
        .rd        (id_rd),
        .rs        (id_rs),
        .imm       (id_imm)
    );

    reg_file rf_inst (
        .clk        (clk),
        .rst        (rst),
        .reg_write  (ex_reg_write && halt_en),
        .rs1        (id_rd),
        .rs2        (id_rs),
        .rd         (ex_rd),
        .write_data (ex_alu_result),
        .read_data1 (id_read_data1),
        .read_data2 (id_read_data2)
    );

    // ID/EX Pipeline Register
    id_ex_reg id_ex_inst (
        .clk            (clk),
        .rst            (rst),
        .en             (halt_en),
        .flush          (flush_halt),
        .read_data1_in  (id_op1),
        .read_data2_in  (id_op2),
        .rd_in          (id_rd),
        .imm_in         (id_imm),
        .reg_write_in   (id_reg_write),
        .alu_src_in     (id_alu_src),
        .alu_ctrl_in    (id_alu_ctrl),
        .halt_in        (id_halt),
        .read_data1_out (ex_read_data1),
        .read_data2_out (ex_read_data2),
        .rd_out         (ex_rd),
        .imm_out        (ex_imm),
        .reg_write_out  (ex_reg_write),
        .alu_src_out    (ex_alu_src),
        .alu_ctrl_out   (ex_alu_ctrl),
        .halt_out       (ex_halt)
    );

    // EX Stage
    assign ex_alu_a = ex_read_data1;
    assign ex_alu_b = (ex_alu_src) ? {5'b0, ex_imm} : ex_read_data2;

    alu alu_inst (
        .a        (ex_alu_a),
        .b        (ex_alu_b),
        .alu_ctrl (ex_alu_ctrl),
        .result   (ex_alu_result),
        .zero     (ex_zero)
    );

    // Hold last valid ALU result
    reg [7:0] result_reg;
    always @(posedge clk) begin
        if (rst)
            result_reg <= 8'b0;
        else if (halt_en && ex_reg_write && ex_rd != 3'b000)
            result_reg <= ex_alu_result;
    end

    assign result = result_reg;

    // Latch halt_flag and gate downstream state
    always @(posedge clk) begin
        if (rst)
            halt_latched <= 1'b0;
        else if (ex_halt)
            halt_latched <= 1'b1;
    end

    assign halt_flag = halt_latched;
    assign zero_flag = ex_zero;
    assign halt_if   = ex_halt || halt_latched;

endmodule
