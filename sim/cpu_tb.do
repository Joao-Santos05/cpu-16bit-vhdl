# Script simples para ModelSim/Questa (executar a partir da pasta sim/: do cpu_tb.do)
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work

vcom -93 ../rtl/alu.vhd
vcom -93 ../rtl/register_file.vhd
vcom -93 ../rtl/control_unit.vhd
vcom -93 ../rtl/datapath.vhd
vcom -93 alu_tb.vhd
vcom -93 register_file_tb.vhd
vcom -93 cpu_tb.vhd

vsim work.cpu_tb
mem load -i ../mif/programa_teste.mif -format mti /cpu_tb/u_datapath/ram

add wave -radix hex /cpu_tb/clk
add wave -radix hex /cpu_tb/rst
add wave -radix hex /cpu_tb/dbg_pc
add wave -radix hex /cpu_tb/dbg_rdm
add wave -radix hex /cpu_tb/dbg_ula
add wave -radix bin /cpu_tb/ledg
add wave -radix bin /cpu_tb/opcode
add wave -radix hex /cpu_tb/u_datapath/u_regfile/regs
run 1100 ns
wave zoom full
