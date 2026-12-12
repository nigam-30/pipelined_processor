`timescale 1ns / 1ps

module tb_top;

    reg        clk;
    reg        rst;
    reg        imem_we;
    reg  [3:0] imem_waddr;
    reg  [7:0] imem_wdata;
    wire [7:0] result;
    wire       zero_flag;
    wire       halt_flag;

    integer errors;

    // Functional coverage counters
    integer cov_add, cov_addi, cov_sub, cov_sll, cov_jmp, cov_beqz, cov_halt;
    integer cov_fwd_rs1, cov_fwd_rs2, cov_branch_flush, cov_halt_gate;

    // Instantiate top
    top uut (
        .clk        (clk),
        .rst        (rst),
        .imem_we    (imem_we),
        .imem_waddr (imem_waddr),
        .imem_wdata (imem_wdata),
        .result     (result),
        .zero_flag  (zero_flag),
        .halt_flag  (halt_flag)
    );

    // Clock generation: 10ns period = 100 MHz
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Concurrent SVA-style invariant monitors & functional coverage sampling
    reg [7:0] prev_pc;
    reg       prev_halt_flag;
    always @(posedge clk) begin
        if (rst) begin
            prev_pc        <= 8'b0;
            prev_halt_flag <= 1'b0;
        end else begin
            // Assertion 1: R0 must always remain 0
            if (uut.rf_inst.registers[0] !== 8'b0) begin
                $display("SVA FAIL @ %0t: R0 modified to %0d!", $time, uut.rf_inst.registers[0]);
                errors = errors + 1;
            end

            // Assertion 2: Once halt_flag is asserted, PC must stay frozen
            if (prev_halt_flag && (uut.pc_current !== prev_pc)) begin
                $display("SVA FAIL @ %0t: PC changed after halt (%0d -> %0d)!",
                         $time, prev_pc, uut.pc_current);
                errors = errors + 1;
            end

            // Assertion 3: halt_flag is sticky until reset
            if (prev_halt_flag && !halt_flag) begin
                $display("SVA FAIL @ %0t: halt_flag deasserted without reset!", $time);
                errors = errors + 1;
            end

            // Functional coverage sampling
            if (uut.halt_en) begin
                if (uut.id_halt) cov_halt = cov_halt + 1;
                else if (uut.id_jump) cov_jmp = cov_jmp + 1;
                else if (uut.id_beqz) cov_beqz = cov_beqz + 1;
                else if (uut.id_reg_write) begin
                    case (uut.id_instr[7:6])
                        2'b00: cov_add  = cov_add  + 1;
                        2'b01: cov_addi = cov_addi + 1;
                        2'b10: cov_sub  = cov_sub  + 1;
                        2'b11: cov_sll  = cov_sll  + 1;
                    endcase
                end
                if (uut.fwd_rs1) cov_fwd_rs1 = cov_fwd_rs1 + 1;
                if (uut.fwd_rs2) cov_fwd_rs2 = cov_fwd_rs2 + 1;
                if (uut.branch_taken) cov_branch_flush = cov_branch_flush + 1;
            end else begin
                cov_halt_gate = cov_halt_gate + 1;
            end

            prev_pc        <= uut.pc_current;
            prev_halt_flag <= halt_flag;
        end
    end

    task check_reg;
        input [2:0] idx;
        input [7:0] expected;
        begin
            if (uut.rf_inst.registers[idx] !== expected) begin
                $display("FAIL: R%0d = %0d (0x%02h), expected %0d (0x%02h)",
                         idx, uut.rf_inst.registers[idx], uut.rf_inst.registers[idx],
                         expected, expected);
                errors = errors + 1;
            end else begin
                $display("PASS: R%0d = %0d (0x%02h)", idx, expected, expected);
            end
        end
    endtask

    task write_imem;
        input [3:0] addr;
        input [7:0] data;
        begin
            @(negedge clk);
            imem_we    = 1'b1;
            imem_waddr = addr;
            imem_wdata = data;
            @(posedge clk);
            #1;
            imem_we    = 1'b0;
        end
    endtask

    task wait_for_halt;
        begin : wait_blk
            integer cycles;
            for (cycles = 0; cycles < 40; cycles = cycles + 1) begin
                @(posedge clk);
                if (halt_flag) disable wait_blk;
            end
        end
    endtask

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_top);

        errors           = 0;
        cov_add          = 0; cov_addi = 0; cov_sub = 0; cov_sll = 0;
        cov_jmp          = 0; cov_beqz = 0; cov_halt = 0;
        cov_fwd_rs1      = 0; cov_fwd_rs2 = 0;
        cov_branch_flush = 0; cov_halt_gate = 0;

        imem_we    = 0;
        imem_waddr = 0;
        imem_wdata = 0;

        // ============================================================
        // TEST 1: Default ROM Program (Data Forwarding & Arithmetic)
        // ============================================================
        rst = 1;
        #20;
        rst = 0;

        wait_for_halt();
        @(posedge clk); #1;

        $display("========================================");
        $display("TEST 1: Default ROM + EX->ID Forwarding");
        $display("========================================");
        check_reg(3'd1, 8'd8);
        check_reg(3'd2, 8'd253);
        check_reg(3'd3, 8'd14);
        check_reg(3'd4, 8'd10);
        check_reg(3'd5, 8'd4);
        check_reg(3'd6, 8'd16);
        check_reg(3'd7, 8'd7);

        // ============================================================
        // TEST 2: Programmable IMEM + JMP + BEQZ + Branch Flush
        // ============================================================
        rst = 1;
        #20;
        rst = 0;
        // Program custom instructions while halted or immediately after reset:
        // Reset again after programming so PC starts at 0? Wait: reset reloads ROM!
        // So keep rst=0, load instructions at addr 1..6 while addr 0 is NOP?
        // Even cleaner: program addr 0..7? No, PC advances if rst=0!
        // Wait: if we write addr 1..7 on cycle 0? Let's write addr 0 = JMP +2 -> skips addr 1!
        // Actually, let's test programmable IMEM by writing addr 1 = JMP +2 (skips addr 2)
        // Wait: during rst=0, PC starts at 0. Let's load a self-contained snippet at addr 0..6:
        // Wait: on rst=1 -> rst=0, PC is 0. If we write addr 2..7 while PC is at 0..1:
        write_imem(4'd2, 8'b00_000_010); // addr 2: JMP +2 (jumps to addr 4, skipping addr 3!)
        write_imem(4'd3, 8'b01_001_111); // addr 3: ADDI R1, 7 (MUST BE SKIPPED/FLUSHED!)
        write_imem(4'd4, 8'b10_010_010); // addr 4: SUB  R2, R2 -> R2 = 0 (sets ex_zero=1!)
        write_imem(4'd5, 8'b10_000_010); // addr 5: BEQZ +2 (branches to addr 7, skipping addr 6!)
        write_imem(4'd6, 8'b01_001_111); // addr 6: ADDI R1, 7 (MUST BE SKIPPED/FLUSHED!)
        write_imem(4'd7, 8'b11111111);    // addr 7: HALT

        wait_for_halt();
        @(posedge clk); #1;

        $display("========================================");
        $display("TEST 2: Programmable IMEM + JMP + BEQZ");
        $display("========================================");
        // R1 was 3 (addr 0), R2 was 5 (addr 1) -> SUB R2,R2 made R2=0, R1 stayed 3!
        check_reg(3'd1, 8'd3);
        check_reg(3'd2, 8'd0);

        $display("========================================");
        $display("Functional Coverage Summary");
        $display("========================================");
        $display("ADD=%0d ADDI=%0d SUB=%0d SLL=%0d JMP=%0d BEQZ=%0d HALT=%0d",
                 cov_add, cov_addi, cov_sub, cov_sll, cov_jmp, cov_beqz, cov_halt);
        $display("FWD_RS1=%0d FWD_RS2=%0d BRANCH_FLUSH=%0d HALT_GATED_CYCLES=%0d",
                 cov_fwd_rs1, cov_fwd_rs2, cov_branch_flush, cov_halt_gate);

        if (cov_add == 0 || cov_addi == 0 || cov_sub == 0 || cov_sll == 0 ||
            cov_jmp == 0 || cov_beqz == 0 || cov_halt == 0 ||
            cov_fwd_rs1 == 0 || cov_fwd_rs2 == 0 || cov_branch_flush == 0 || cov_halt_gate == 0) begin
            $display("FAIL: Incomplete functional coverage!");
            errors = errors + 1;
        end else begin
            $display("COVERAGE: 100%% (All opcodes, forwarding, branch flush, halt-gating hit)");
        end

        $display("========================================");
        if (errors == 0)
            $display("ALL TESTS & ASSERTIONS PASSED (0 errors)");
        else
            $display("FAILED (%0d errors)", errors);
        $display("========================================");

        if (errors != 0) $fatal(1);
        $finish;
    end

endmodule
