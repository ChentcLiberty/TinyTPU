#============================================================================
# TinyTPU 仿真 Makefile (VCS + Verdi)
#============================================================================
# 使用方法:
#   make run_pe      - 编译并仿真 PE 模块
#   make verdi_pe    - 用 Verdi 查看 PE 波形
#   make golden      - 运行 Python Golden Model
#   make clean       - 清理
#============================================================================

# 目录
RTL_DIR   := ../rtl
TB_DIR    := ../tb
MODEL_DIR := ../model

# VCS 编译选项
VCS_FLAGS := -full64 -sverilog +v2k -timescale=1ns/1ps \
             -debug_access+all \
             -kdb \
             +lint=TFIPC-L

# Verdi 选项
VERDI_FLAGS := -full64

#============================================================================
# PE 模块
#============================================================================
PE_RTL := $(RTL_DIR)/core/pe.sv
PE_TB  := $(TB_DIR)/tb_pe.sv

.PHONY: compile_pe run_pe verdi_pe

compile_pe:
@echo "========================================"
@echo "🔧 编译 PE 模块 (VCS)"
@echo "========================================"
vcs $(VCS_FLAGS) $(PE_RTL) $(PE_TB) -o simv_pe
@echo "✅ 编译完成"

run_pe: compile_pe
@echo ""
@echo "========================================"
@echo "🚀 运行 PE 仿真"
@echo "========================================"
./simv_pe
@echo ""
@echo "✅ 仿真完成，波形文件: pe.fsdb"

verdi_pe:
@echo "📊 启动 Verdi..."
verdi $(VERDI_FLAGS) -ssf pe.fsdb &

#============================================================================
# Systolic Array (待实现)
#============================================================================
.PHONY: run_systolic

run_systolic:
@echo "⚠️  Systolic Array 尚未实现"

#============================================================================
# Python Golden Model
#============================================================================
.PHONY: golden

golden:
@echo "========================================"
@echo "🐍 运行 Python Golden Model"
@echo "========================================"
cd $(MODEL_DIR) && python3 golden_model.py

#============================================================================
# 清理
#============================================================================
.PHONY: clean

clean:
@echo "🧹 清理..."
rm -rf simv* csrc *.fsdb *.log *.key
rm -rf DVEfiles *.vpd ucli.key
rm -rf verdiLog novas.* *.conf *.rc
rm -rf $(MODEL_DIR)/*.txt $(MODEL_DIR)/__pycache__
@echo "✅ 清理完成"

#============================================================================
# 帮助
#============================================================================
.PHONY: help

help:
@echo "TinyTPU Makefile (VCS + Verdi)"
@echo "=============================="
@echo "  make run_pe      编译并仿真 PE"
@echo "  make verdi_pe    Verdi 查看波形"
@echo "  make golden      运行 Golden Model"
@echo "  make clean       清理"
