# Read-only Vivado check. Use after opening the intended synthesized or implemented design.
# Example: source cek_ja.tcl
# Checks I/O assignments on physical balls. Check printed port functions and polarity manually.
set afe06_err 0
foreach {ball ja func direction} {G13 JA1 IRQ OUT B11 JA2 TX_EN OUT A11 JA3 TX_MOD OUT D12 JA4 RX_DATA IN} {
    set found [get_ports -quiet -filter "PACKAGE_PIN == $ball"]
    if {[llength $found] != 1} {
        puts "PERIKSA $ja $ball ($func) - port hilang atau ganda"
        incr afe06_err
        continue
    }
    set io [get_property IOSTANDARD $found]
    set dir [get_property DIRECTION $found]
    puts "$ja $ball $found ($dir, $io), target $func $direction LVCMOS33"
    if {$io ne "LVCMOS33" || $dir ne $direction} {incr afe06_err}
}
if {$afe06_err} {error "Ada $afe06_err ketidaksesuaian pin. Periksa revisi board dan XDC."}
puts "Periksa sendiri nama, fungsi, polaritas, timing, CDC dan DRC. Skrip ini tidak membuat bitstream."
