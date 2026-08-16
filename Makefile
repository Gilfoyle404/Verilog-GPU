# Requires Icarus Verilog (iverilog/vvp). On Debian/Ubuntu: sudo apt install iverilog

RTL = rtl/pe.v rtl/systolic_array.v
TB  = tb/tb_systolic_array.v
OUT = sim/tb_systolic_array.out
VCD = sim/tb_systolic_array.vcd

.PHONY: sim wave clean

sim: $(OUT)
	vvp $(OUT)

$(OUT): $(RTL) $(TB)
	mkdir -p sim
	iverilog -g2012 -o $(OUT) $(TB) $(RTL)

wave: $(VCD)
	gtkwave $(VCD) &

clean:
	rm -rf sim/*.out sim/*.vcd
