//============================================================================
// Module: tb_pe.sv
// Description: Testbench for PE module (VCS compatible)
//============================================================================

`timescale 1ns/1ps

module tb_pe;

    //========================================================================
    // 参数
    //========================================================================
    parameter DATA_WIDTH = 8;
    parameter ACC_WIDTH  = 32;
    parameter CLK_PERIOD = 10;  // 100MHz
    
    //========================================================================
    // 信号
    //========================================================================
    logic                    clk;
    logic                    rst_n;
    logic                    w_load_en;
    logic                    acc_clear;
    logic                    acc_en;
    logic [DATA_WIDTH-1:0]   w_in;
    logic [DATA_WIDTH-1:0]   w_out;
    logic [DATA_WIDTH-1:0]   a_in;
    logic [DATA_WIDTH-1:0]   a_out;
    logic [ACC_WIDTH-1:0]    psum_in;
    logic [ACC_WIDTH-1:0]    psum_out;
    
    // 统计
    int test_count = 0;
    int pass_count = 0;
    int fail_count = 0;
    
    //========================================================================
    // DUT
    //========================================================================
    pe #(
        .DATA_WIDTH(DATA_WIDTH),
        .ACC_WIDTH(ACC_WIDTH)
    ) u_pe (
        .clk        (clk),
        .rst_n      (rst_n),
        .w_load_en  (w_load_en),
        .acc_clear  (acc_clear),
        .acc_en     (acc_en),
        .w_in       (w_in),
        .w_out      (w_out),
        .a_in       (a_in),
        .a_out      (a_out),
        .psum_in    (psum_in),
        .psum_out   (psum_out)
    );
    
    //========================================================================
    // 时钟
    //========================================================================
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    
    //========================================================================
    // 辅助任务
    //========================================================================
    task automatic check_result(string name, logic [ACC_WIDTH-1:0] expected, logic [ACC_WIDTH-1:0] actual);
        test_count++;
        if (expected === actual) begin
            pass_count++;
            $display("[PASS] %s: expected=%0d, actual=%0d", name, $signed(expected), $signed(actual));
        end else begin
            fail_count++;
            $display("[FAIL] %s: expected=%0d, actual=%0d", name, $signed(expected), $signed(actual));
        end
    endtask
    
    task automatic do_reset();
        rst_n = 0;
        w_load_en = 0;
        acc_clear = 0;
        acc_en = 0;
        w_in = 0;
        a_in = 0;
        psum_in = 0;
        repeat(2) @(posedge clk);
        rst_n = 1;
        @(posedge clk);
    endtask
    
    task automatic load_weight(input logic signed [DATA_WIDTH-1:0] weight);
        @(posedge clk);
        w_in = weight;
        w_load_en = 1;
        @(posedge clk);
        w_load_en = 0;
    endtask
    
    task automatic do_mac(input logic signed [DATA_WIDTH-1:0] activation, input logic signed [ACC_WIDTH-1:0] psum);
        @(posedge clk);
        a_in = activation;
        psum_in = psum;
        acc_en = 1;
        @(posedge clk);  // activation 采样
        @(posedge clk);  // MAC 计算
        acc_en = 0;
    endtask
    
    //========================================================================
    // 主测试
    //========================================================================
    initial begin
        $display("");
        $display("========================================");
        $display("      PE Module Testbench (VCS)");
        $display("========================================");
        
        // Test 1: 复位
        $display("\n[Test 1] Reset");
        do_reset();
        check_result("Reset", 0, psum_out);
        
        // Test 2: 基础 MAC (3 × 4 = 12)
        $display("\n[Test 2] Basic MAC: 3 × 4 + 0 = 12");
        do_reset();
        load_weight(8'sd3);
        do_mac(8'sd4, 32'd0);
        check_result("3×4+0", 32'sd12, psum_out);
        
        // Test 3: 带 psum
        $display("\n[Test 3] MAC with psum: 3 × 4 + 10 = 22");
        do_reset();
        load_weight(8'sd3);
        do_mac(8'sd4, 32'sd10);
        check_result("3×4+10", 32'sd22, psum_out);
        
        // Test 4: 负权重
        $display("\n[Test 4] Negative weight: -5 × 6 = -30");
        do_reset();
        load_weight(-8'sd5);
        do_mac(8'sd6, 32'd0);
        check_result("-5×6", -32'sd30, psum_out);
        
        // Test 5: 负激活
        $display("\n[Test 5] Negative activation: 7 × -8 = -56");
        do_reset();
        load_weight(8'sd7);
        do_mac(-8'sd8, 32'd0);
        check_result("7×-8", -32'sd56, psum_out);
        
        // Test 6: 双负
        $display("\n[Test 6] Both negative: -3 × -4 = 12");
        do_reset();
        load_weight(-8'sd3);
        do_mac(-8'sd4, 32'd0);
        check_result("-3×-4", 32'sd12, psum_out);
        
        // Test 7: 最大正值
        $display("\n[Test 7] Max positive: 127 × 127 = 16129");
        do_reset();
        load_weight(8'sd127);
        do_mac(8'sd127, 32'd0);
        check_result("127×127", 32'sd16129, psum_out);
        
        // Test 8: 最小负值
        $display("\n[Test 8] Min negative: -128 × -128 = 16384");
        do_reset();
        load_weight(-8'sd128);
        do_mac(-8'sd128, 32'd0);
        check_result("-128×-128", 32'sd16384, psum_out);
        
        // Test 9: Weight Stationary
        $display("\n[Test 9] Weight Stationary (同一权重多次计算)");
        do_reset();
        load_weight(8'sd5);
        do_mac(8'sd2, 32'd0);
        check_result("5×2", 32'sd10, psum_out);
        do_mac(8'sd3, 32'd0);
        check_result("5×3", 32'sd15, psum_out);
        do_mac(8'sd4, 32'd0);
        check_result("5×4", 32'sd20, psum_out);
        
        // Test 10: 累加器清零
        $display("\n[Test 10] Accumulator Clear");
        do_reset();
        load_weight(8'sd10);
        do_mac(8'sd10, 32'd0);
        check_result("Before clear", 32'sd100, psum_out);
        @(posedge clk);
        acc_clear = 1;
        @(posedge clk);
        acc_clear = 0;
        check_result("After clear", 32'sd0, psum_out);
        
        // 总结
        $display("");
        $display("========================================");
        $display("         Test Summary");
        $display("========================================");
        $display("Total: %0d | Pass: %0d | Fail: %0d", test_count, pass_count, fail_count);
        $display("========================================");
        
        if (fail_count == 0)
            $display(">>> ALL TESTS PASSED <<<");
        else
            $display(">>> SOME TESTS FAILED <<<");
        
        $display("");
        #100;
        $finish;
    end
    
    //========================================================================
    // 波形 (VCS + Verdi)
    //========================================================================
    initial begin
        $fsdbDumpfile("pe.fsdb");
        $fsdbDumpvars(0, tb_pe, "+all");
    end

endmodule
