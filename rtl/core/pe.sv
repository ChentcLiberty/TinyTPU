//============================================================================
// Module: pe.sv
// Description: Processing Element for Weight Stationary Systolic Array
// Author: TinyTPU Project
// 
// 功能说明：
//   Systolic Array 的基本计算单元，执行乘累加 (MAC) 操作：
//   psum_out = weight × activation + psum_in
//
// 数据流 (Weight Stationary):
//   - 权重: 加载一次后驻留在 PE 内部
//   - 激活: 从左向右流过，传递给下一个 PE
//   - 部分和: 从上向下累加
//============================================================================

module pe #(
    parameter DATA_WIDTH = 8,           // 输入数据宽度 (INT8)
    parameter ACC_WIDTH  = 32           // 累加器宽度 (INT32)
)(
    input  logic                    clk,
    input  logic                    rst_n,      // 异步复位，低有效
    
    // 控制信号
    input  logic                    w_load_en,  // 权重加载使能
    input  logic                    acc_clear,  // 累加器清零
    input  logic                    acc_en,     // 累加使能
    
    // 权重接口 (级联加载)
    input  logic [DATA_WIDTH-1:0]   w_in,       // 权重输入
    output logic [DATA_WIDTH-1:0]   w_out,      // 权重输出
    
    // 激活接口 (水平流动)
    input  logic [DATA_WIDTH-1:0]   a_in,       // 激活输入
    output logic [DATA_WIDTH-1:0]   a_out,      // 激活输出
    
    // 部分和接口 (垂直流动)
    input  logic [ACC_WIDTH-1:0]    psum_in,    // 部分和输入
    output logic [ACC_WIDTH-1:0]    psum_out    // 部分和输出
);

    //========================================================================
    // 内部寄存器
    //========================================================================
    logic signed [DATA_WIDTH-1:0] weight_reg;      // 权重寄存器
    logic signed [DATA_WIDTH-1:0] activation_reg;  // 激活寄存器
    logic signed [ACC_WIDTH-1:0]  accumulator;     // 累加器
    
    //========================================================================
    // 乘法结果
    //========================================================================
    logic signed [2*DATA_WIDTH-1:0] mult_result;
    assign mult_result = weight_reg * activation_reg;
    
    //========================================================================
    // 权重寄存器 (Weight Stationary)
    //========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            weight_reg <= '0;
        end else if (w_load_en) begin
            weight_reg <= $signed(w_in);
        end
    end
    assign w_out = weight_reg;
    
    //========================================================================
    // 激活寄存器 (流水线)
    //========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            activation_reg <= '0;
        end else begin
            activation_reg <= $signed(a_in);
        end
    end
    assign a_out = activation_reg;
    
    //========================================================================
    // 累加器
    //========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            accumulator <= '0;
        end else if (acc_clear) begin
            accumulator <= '0;
        end else if (acc_en) begin
            accumulator <= $signed(psum_in) + $signed(mult_result);
        end
    end
    assign psum_out = accumulator;

endmodule
