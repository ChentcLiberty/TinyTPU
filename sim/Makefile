#============================================================================
# TinyTPU 仿真 Makefile (VCS + Verdi)
#============================================================================

RTL_DIR   := ../rtl
TB_DIR    := ../tb
MODEL_DIR := ../model

VCS_FLAGS := -full64 -sverilog +v2k -timescale=1ns/1ps \
             -debug_access+all -kdb +lint=TFIPC-L

PE_RTL := $(RTL_DIR)/core/pe.sv
PE_TB  := $(TB_DIR)/tb_pe.sv

.PHONY: compile_pe run_pe verdi_pe golden clean help

compile_pe:
@echo "========================================"
@echo "编译 PE 模块 (VCS)"
@echo "========================================"
vcs $(VCS_FLAGS) $(PE_RTL) $(PE_TB) -o simv_pe

run_pe: compile_pe
@echo "========================================"
@echo "运行 PE 仿真"
@echo "========================================"
./simv_pe

verdi_pe:
verdi -full64 -ssf pe.fsdb &

golden:
@echo "========================================"
@echo "运行 Python Golden Model"
@echo "========================================"
cd $(MODEL_DIR) && python3 golden_model.py

clean:
rm -rf simv* csrc *.fsdb *.log *.key DVEfiles *.vpd ucli.key
rm -rf verdiLog novas.* *.conf *.rc
rm -rf $(MODEL_DIR)/__pycache__

help:
@echo "make run_pe    - 编译并仿真 PE"
@echo "make verdi_pe  - Verdi 查看波形"
@echo "make golden    - 运行 Golden Model"
@echo "make clean     - 清理"
