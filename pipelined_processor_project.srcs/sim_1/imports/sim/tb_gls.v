`timescale 1ns / 1ps

module tb_gls;

    reg        clk;
    reg        rst;
    reg        imem_we;
    reg  [3:0] imem_waddr;
    reg  [7:0] imem_wdata;
    wire [7:0] result;
    wire       zero_flag;
    wire       halt_flag;

    integer errors;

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

`ifndef FUNCTIONAL
    initial begin
        $sdf_annotate("openlane/runs/PPA_12ns/final/sdf/nom_tt_025C_1v80/top__nom_tt_025C_1v80.sdf", uut);
    end
`endif

    // 12 ns clock period (83.3 MHz signoff)
    initial begin
        clk = 0;
        forever #6 clk = ~clk;
    end

    initial begin
        errors     = 0;
        imem_we    = 0;
        imem_waddr = 0;
        imem_wdata = 0;

        rst = 1;
        #24;
        rst = 0;

        begin : wait_halt
            integer cycles;
            for (cycles = 0; cycles < 40; cycles = cycles + 1) begin
                @(posedge clk);
                if (halt_flag === 1'b1) disable wait_halt;
            end
        end

        @(posedge clk);
        #1;

        $display("========================================");
        $display("SDF-Annotated Gate-Level Sim (Sky130)");
        $display("========================================");

        if (halt_flag !== 1'b1) begin
            $display("FAIL: halt_flag = %b, expected 1", halt_flag);
            errors = errors + 1;
        end else begin
            $display("PASS: halt_flag = 1");
        end

        if (result !== 8'd7) begin
            $display("FAIL: Final result = %0d, expected 7", result);
            errors = errors + 1;
        end else begin
            $display("PASS: Final result = 7");
        end

        $display("========================================");
        if (errors == 0)
            $display("SDF GLS PASSED (0 errors)");
        else
            $display("SDF GLS FAILED (%0d errors)", errors);
        $display("========================================");

        if (errors != 0) $fatal(1);
        $finish;
    end

endmodule
