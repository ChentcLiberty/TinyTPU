# TinyTPU - Transformer 推理加速器

> 一个面向学习和求职的 AI 加速器项目，从零实现 8×8 Weight Stationary Systolic Array

---

## 🎯 这个项目加速什么？

TinyTPU 专门加速 **Transformer 模型推理** 中的矩阵乘法 (GEMM) 运算。

### Transformer 中的计算瓶颈
```
┌─────────────────────────────────────────────────────────────────┐
│                    Transformer Block                             │
├─────────────────────────────────────────────────────────────────┤
│  Multi-Head Attention:                                           │
│    Q = X × W_Q    ←── GEMM: [batch, seq, 768] × [768, 768]      │
│    K = X × W_K    ←── GEMM                                       │
│    V = X × W_V    ←── GEMM                                       │
│    Attn = softmax(Q×K^T/√d) × V  ←── 2个GEMM                    │
│                                                                  │
│  MLP Block:                                                      │
│    Hidden = GELU(X × W1)  ←── GEMM: [batch,seq,768]×[768,3072]  │
│    Output = Hidden × W2   ←── GEMM: [batch,seq,3072]×[3072,768] │
└─────────────────────────────────────────────────────────────────┘

单次 GPT-2 推理 (12层): ~11B FLOPs，主要是矩阵乘法
```

### 为什么用 Systolic Array？

| 传统方法 | Systolic Array |
|----------|----------------|
| 每次计算都访存 | 数据在PE间流动复用 |
| 带宽瓶颈 | 带宽效率高 |
| 不规则访存 | 规则数据流，易流水线 |

---

## 📊 项目进度
```
═══════════════════════════════════════════════════════════════════
📊 TinyTPU 项目进度 [Week 1/12]
═══════════════════════════════════════════════════════════════════

Phase 1 - 基础计算核心 (RTL)    [██░░░░░░░░] 20%
  ├─ PE (Processing Element)    🔄 进行中
  ├─ Systolic Array 8x8         ⬜ 未开始
  ├─ Vector Unit                ⬜ 未开始
  └─ Activation Unit            ⬜ 未开始

Phase 2 - 存储系统              [░░░░░░░░░░] 0%
  ├─ Weight Buffer              ⬜ 未开始
  ├─ Activation Buffer          ⬜ 未开始
  └─ Buffer Controller          ⬜ 未开始

Phase 3 - 控制器                [░░░░░░░░░░] 0%
  ├─ FSM                        ⬜ 未开始
  ├─ Instruction Decoder        ⬜ 未开始
  └─ Top Controller             ⬜ 未开始

Phase 4 - 验证环境              [░░░░░░░░░░] 0%
  ├─ SV Testbenches             ⬜ 未开始
  └─ UVM Environment            ⬜ 未开始

Phase 5 - 系统集成              [░░░░░░░░░░] 0%
  ├─ Top Integration            ⬜ 未开始
  ├─ e203 SoC 集成              ⬜ 未开始
  └─ End-to-End Demo            ⬜ 未开始

═══════════════════════════════════════════════════════════════════
总进度: [█░░░░░░░░░░░░░░░░░░░] 5% (0/20 模块完成)
═══════════════════════════════════════════════════════════════════
```

图例: ✅完成 | 🔄进行中 | ⬜未开始 | ❌需修复

---

## 🏗️ 架构概览
```
┌─────────────────────────────────────────────────────────────────┐
│                         TinyTPU Top                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│   ┌─────────────┐     ┌─────────────┐     ┌─────────────┐       │
│   │  Controller │────▶│  Systolic   │────▶│   Output    │       │
│   │    (FSM)    │     │  Array 8×8  │     │   Buffer    │       │
│   └─────────────┘     └─────────────┘     └─────────────┘       │
│          │                   ▲                                   │
│          ▼                   │                                   │
│   ┌─────────────┐     ┌─────────────┐                           │
│   │   Weight    │     │ Activation  │                           │
│   │   Buffer    │     │   Buffer    │                           │
│   └─────────────┘     └─────────────┘                           │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### 技术规格

| 参数 | 值 |
|------|-----|
| 阵列大小 | 8×8 PE |
| 输入数据 | INT8 (8-bit有符号) |
| 累加器 | INT32 (32-bit) |
| 数据流 | Weight Stationary |
| 目标频率 | 200 MHz |
| 峰值算力 | 25.6 GOPS |

---

## 📁 目录结构
```
TinyTPU/
├── README.md              # 本文件
├── DEBUG_LOG.md           # Debug 记录
├── docs/
│   ├── architecture.md    # 架构文档
│   └── interview_qa.md    # 面试准备
├── rtl/
│   ├── core/              # PE, Systolic Array
│   ├── memory/            # Buffers
│   └── control/           # FSM, Controller
├── tb/                    # Testbench
├── uvm/                   # UVM 验证 (后期)
├── model/                 # Python Golden Model
└── sim/                   # 仿真脚本 (VCS+Verdi)
```

---

## 🔧 开发环境

| 工具 | 版本 |
|------|------|
| OS | CentOS 7.9 |
| 仿真 | VCS T-2022.06 |
| 波形 | Verdi T-2022.06 |
| Python | 3.12.7 |
| Git | 2.18.4 |

### 快速开始
```bash
cd ~/TinyTPU/sim
make run_pe      # 编译并仿真 PE 模块
make verdi_pe    # 用 Verdi 查看波形
make golden      # 运行 Python Golden Model
```

---

## 🎓 学习笔记

### Week 1: PE 模块

*(待补充)*

---

## 📝 更新日志

### 2025-01-04
- 项目初始化
- 创建目录结构
- PE 模块开发中

---

## 🔗 后续计划

- [ ] Phase 1: 完成计算核心
- [ ] Phase 2: 完成存储系统  
- [ ] Phase 3: 完成控制器
- [ ] Phase 4: UVM 验证环境
- [ ] Phase 5: e203 SoC 集成
