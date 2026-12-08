brew install verilator

//단일 72-트릿 PE 코어 검증:
verilator --binary -j 0 --top-module tb_taegeuk_pe taegeuk_aje_asic_pe.sv && ./obj_dir/Vtb_taegeuk_pe


//64-PE 최상위 SoC 전체 검증:
verilator --binary -j 0 --top-module tb_taegeuk_npu_soc taegeuk_aje_asic_pe.sv taegeuk_npu_top.sv && ./obj_dir/Vtb_taegeuk_npu_soc
 

//64-PE Secure SoC In-Memory Decryption & Polarity Inversion 100% verified
mkdir -p /tmp/taegeuk_sim && cp taegeuk_aje_asic_pe.sv taegeuk_npu_top.sv /tmp/taegeuk_sim/ && cd /tmp/taegeuk_sim && verilator --binary -j 0 --top-module tb_taegeuk_npu_soc taegeuk_aje_asic_pe.sv taegeuk_npu_top.sv && ./obj_dir/Vtb_taegeuk_npu_soc



