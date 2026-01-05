# PE 模块详细教程

> 本文档详细解释 Processing Element (PE) 的设计原理和 RTL 实现

---

## 1. PE 是什么？

PE (Processing Element) 是 Systolic Array 的**最小计算单元**。

### 1.1 核心功能

PE 执行一个简单的 **乘累加 (MAC)** 操作：
```
psum_out = weight × activation + psum_in
```

用数学公式表示矩阵乘法 C = A × B：
```
C[i][j] = Σ(k=0 to K-1) A[i][k] × B[k][j]
```

每个 PE 计算的就是这个求和中的**一次乘法和一次加法**。

### 1.2 在 Systolic Array 中的位置
```
8×8 Systolic Array 中有 64 个 PE：

     激活输入 (从左到右流动)
        ↓   ↓   ↓   ↓   ↓   ↓   ↓   ↓
      ┌───┬───┬───┬───┬───┬───┬───┬───┐
   →  │PE │PE │PE │PE │PE │PE │PE │PE │ → 激活输出
      ├───┼───┼───┼───┼───┼───┼───┼───┤
   →  │PE │PE │PE │PE │PE │PE │PE │PE │ →
      ├───┼───┼───┼───┼───┼───┼───┼───┤
   →  │PE │PE │PE │PE │PE │PE │PE │PE │ →
      ├───┼───┼───┼───┼───┼───┼───┼───┤
   →  │PE │...│...│...│...│...│...│PE │ →
      └───┴───┴───┴───┴───┴───┴───┴───┘
        ↓   ↓   ↓   ↓   ↓   ↓   ↓   ↓
              部分和输出 (从上到下累加)
```

---

## 2. Weight Stationary 数据流

"Weight Stationary" 是一种数据复用策略：

### 2.1 三种数据流对比

| 数据流类型 | 驻留数据 | 流动数据 | 适用场景 |
|------------|----------|----------|----------|
| **Weight Stationary** | 权重 | 激活、部分和 | 大权重矩阵 |
| Output Stationary | 输出 | 权重、激活 | 大输出矩阵 |
| Row Stationary | 行数据 | 其他 | 通用 |

### 2.2 Weight Stationary 工作流程
```
第一阶段：加载权重 (只做一次)
═══════════════════════════════════════

w_load_en = 1 时，权重从 w_in 加载到内部寄存器：

    时刻 T0        时刻 T1        时刻 T2
    ┌─────┐       ┌─────┐       ┌─────┐
    │ W=0 │  -->  │ W=3 │  -->  │ W=3 │ (保持)
    └─────┘       └─────┘       └─────┘
       ↑
    w_in=3
    w_load_en=1


第二阶段：计算 (重复多次)
═══════════════════════════════════════

权重不变，激活和部分和流过：

    周期 1          周期 2          周期 3
   a_in=2          a_in=5          a_in=7
   psum_in=0       psum_in=0       psum_in=0
      ↓              ↓               ↓
   ┌─────┐        ┌─────┐        ┌─────┐
   │ W=3 │        │ W=3 │        │ W=3 │  ← 权重不变！
   │     │        │     │        │     │
   │3×2=6│        │3×5=15│       │3×7=21│
   └─────┘        └─────┘        └─────┘
      ↓              ↓               ↓
   psum_out=6    psum_out=15    psum_out=21
```

### 2.3 为什么这样设计？

**带宽节省**：
- 权重矩阵通常很大 (如 768×768 = 590K 参数)
- 如果每次计算都加载权重，带宽会成为瓶颈
- Weight Stationary: 权重只加载一次，激活流过时复用

---

## 3. RTL 代码详解

### 3.1 模块接口
```systemverilog
module pe #(
    parameter DATA_WIDTH = 8,    // 输入数据位宽
    parameter ACC_WIDTH  = 32    // 累加器位宽
)(
    // 时钟和复位
    input  logic clk,
    input  logic rst_n,          // 异步复位，低电平有效
    
    // 控制信号
    input  logic w_load_en,      // 权重加载使能
    input  logic acc_clear,      // 累加器清零
    input  logic acc_en,         // 累加使能
    
    // 数据接口
    input  logic [DATA_WIDTH-1:0] w_in,      // 权重输入
    output logic [DATA_WIDTH-1:0] w_out,     // 权重输出
    input  logic [DATA_WIDTH-1:0] a_in,      // 激活输入
    output logic [DATA_WIDTH-1:0] a_out,     // 激活输出
    input  logic [ACC_WIDTH-1:0]  psum_in,   // 部分和输入
    output logic [ACC_WIDTH-1:0]  psum_out   // 部分和输出
);
```

**接口说明**：

| 信号 | 作用 | 连接 |
|------|------|------|
| `w_in/w_out` | 权重级联 | 连接到上/下方 PE |
| `a_in/a_out` | 激活传递 | 连接到左/右方 PE |
| `psum_in/psum_out` | 部分和累加 | 连接到上/下方 PE |

### 3.2 内部寄存器
```systemverilog
// 权重寄存器 - 加载后保持不变
logic signed [DATA_WIDTH-1:0] weight_reg;

// 激活寄存器 - 每周期更新，形成流水线
logic signed [DATA_WIDTH-1:0] activation_reg;

// 累加器 - 存储 MAC 结果
logic signed [ACC_WIDTH-1:0]  accumulator;
```

**为什么要用寄存器？**

1. **weight_reg**: 实现 Weight Stationary，权重驻留
2. **activation_reg**: 流水线寄存器，同步数据流动
3. **accumulator**: 存储计算结果

### 3.3 乘法器
```systemverilog
logic signed [2*DATA_WIDTH-1:0] mult_result;  // 16-bit
assign mult_result = weight_reg * activation_reg;
```

**关键点**：
- 8-bit × 8-bit = 16-bit (防止溢出)
- 使用 `signed` 声明，支持负数
- 组合逻辑，无延迟

### 3.4 权重寄存器逻辑
```systemverilog
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        weight_reg <= '0;           // 复位时清零
    end else if (w_load_en) begin
        weight_reg <= $signed(w_in); // 加载新权重
    end
    // else: 保持不变 (Weight Stationary 核心!)
end

assign w_out = weight_reg;  // 传递给下一个 PE
```

**时序图**：
```
clk        ─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─
            └─┘ └─┘ └─┘ └─┘ └─┘
w_load_en  ────┐   ┌─────────────
               └───┘
w_in       ────╳ 5 ╳─────────────
weight_reg ────────╳ 5 ╳─────────  ← 一直保持为 5
```

### 3.5 激活寄存器逻辑
```systemverilog
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        activation_reg <= '0;
    end else begin
        activation_reg <= $signed(a_in);  // 每周期采样
    end
end

assign a_out = activation_reg;  // 传递给右边的 PE
```

**作用**：
- 形成流水线，数据同步流动
- 延迟一个周期传递给下一个 PE

### 3.6 累加器逻辑
```systemverilog
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        accumulator <= '0;
    end else if (acc_clear) begin
        accumulator <= '0;              // 清零
    end else if (acc_en) begin
        // MAC: weight × activation + psum_in
        accumulator <= $signed(psum_in) + $signed(mult_result);
    end
    // else: 保持当前值
end

assign psum_out = accumulator;
```

**控制信号优先级**：
1. `rst_n = 0` → 复位清零 (最高优先级)
2. `acc_clear = 1` → 软件清零
3. `acc_en = 1` → 执行 MAC
4. 其他 → 保持

---

## 4. 为什么累加器是 32-bit？

### 4.1 溢出分析
```
单次乘法最大值:
  127 × 127 = 16,129      (需要 15 bits)
  -128 × -128 = 16,384    (需要 15 bits)
  127 × -128 = -16,256    (需要 15 bits)

多次累加 (假设 256 次):
  最大正值: 16,129 × 256 = 4,129,024   (需要 23 bits)
  最小负值: -16,256 × 256 = -4,161,536 (需要 23 bits)

选择 
  - 提供充足余量
  - 对齐常见 CPU 数据宽度
  - 支持更长的累加链
```

### 4.2 INT8 × INT8 → INT32 的意义
```
神经网络推理中:
  C[i][j] = Σ(k) A[i][k] × B[k][j]

对于 K=768 (如 Transformer 的 d_model):
  最多累加 768 次
  需要 log2(768 × 16384) ≈ 24 bits
  
32-bit 完全足够!
```

---

## 5. 信号时序详解

### 5.1 完整的 MAC 操作时序
```
         │←─ 加载权重 ─→│←───── MAC 计算 ─────→│
         
clk      ─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─
          └─┘ └─┘ └─┘ └─┘ └─┘ └─┘ └─┘ └─┘

w_load_en ──┐   ┌───────────────────────────
            └───┘

w_in      ──╳ W ╳───────────────────────────

acc_en    ──────────────┐       ┌───────────
                        └───────┘

a_in      ──────────────╳ A1 ╳──────────────

psum_in   ──────────────╳ P1 ╳──────────────

weight_reg ─────╳ W ╳───────────────────────

act_reg   ──────────────────╳ A1 ╳──────────  (延迟1周期)

psum_out  ──────────────────────╳W×A1+P1╳───  (延迟2周期)
```

### 5.2 延迟分析

| 操作 | 延迟 (周期) |
|------|-------------|
| 权重加载 | 1 |
| 激活采样 | 1 |
| MAC 计算 | 1 |
| **总延迟** | **2** (从 a_in 到 psum_out) |

---

## 6. 常见问题解答

### Q1: 为什么用 `always_ff` 而不是 `always @(posedge clk)`？

**A**: `always_ff` 是 SystemVerilog 语法，明确表示这是时序逻辑：
- 编译器会检查：必须用非阻塞赋值 `<=`
- 代码意图更清晰
- 综合工具更容易优化

### Q2: 什么是 `$signed()` 函数？

**A**: 强制将数据解释为有符号数：
```systemverilog
// 没有 $signed:
logic [7:0] a = 8'hFF;  // 255 (无符号)
logic [7:0] b = 8'h01;  // 1
logic [15:0] c = a * b; // 255 × 1 = 255

// 有 $signed:
logic signed [15:0] d = $signed(a) * $signed(b);
// -1 × 1 = -1 (正确的有符号乘法!)
```

### Q3: `'0` 是什么意思？

**A**: SystemVerilog 中表示"所有位都是 0"：
```systemverilog
logic [31:0] x;
x <= '0;    // 等价于 x <= 32'b0;
x <= '1;    // 等价于 x <= 32'hFFFFFFFF; (所有位为1)
```

### Q4: 为什么复位用 `negedge rst_n`？

**A**: 异步复位，低电平有效：
- `negedge rst_n`: 检测 rst_n 的下降沿
- 工业界常用惯例
- 优点：复位不依赖时钟，可靠性高

---

## 7. 验证要点

### 7.1 必须测试的场景

| 测试类型 | 测试用例 |
|----------|----------|
| 基础功能 | 正数 × 正数 |
| 负数处理 | 负 × 正, 正 × 负, 负 × 负 |
| 边界值 | 127 × 127, -128 × -128 |
| 数据流 | 权重保持不变 (Weight Stationary) |
| 控制信号 | acc_clear 清零功能 |
| 数据传递 | w_out, a_out 正确传递 |

### 7.2 常见 Bug

| Bug | 症状 | 解决方法 |
|-----|------|----------|
| 符号错误 | 负数计算结果错误 | 使用 `$signed()` |
| 位宽截断 | 大数结果不对 | 检查中间结果位宽 |
| 时序错乱 | 结果提前/延迟出现 | 画时序图分析 |

---

## 8. 下一步

理解 PE 后，下一步是将 64 个 PE 组成 8×8 Systolic Array：
```
Systolic Array = 8×8 个 PE + 数据流控制

关键挑战:
1. PE 间的数据连接
2. 边界处理 (第一行 psum_in = 0)
3. 启动和排空时序
```

