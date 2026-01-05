RTL_DIR   := ../rtl
TB_DIR    := ../tb
MODEL_DIR := ../model

VCS_FLAGS := -full64 -sverilog +v2k -timescale=1ns/1ps -debug_access+all -kdb

PE_RTL := $(RTL_DIR)/core/pe.sv
PE_TB  := $(TB_DIR)/tb_pe.sv

.PHONY: run_pe verdi_pe golden clean

run_pe:
	vcs $(VCS_FLAGS) $(PE_RTL) $(PE_TB) -o simv_pe && ./simv_pe

verdi_pe:
	verdi -full64 -ssf pe.fsdb &

golden:
	cd $(MODEL_DIR) && python3 golden_model.py

clean:
	rm -rf simv* csrc *.fsdb *.log *.key DVEfiles verdiLog novas.* *.conf *.rc
