# Source Follower Gain Meter

A small PCB that measures the voltage gain of its own BSS138 source follower and shows it on a 4-digit display. It plugs onto the [TriPi](https://kuantek.com.tr/TriPi-FPGA-Development-Board) FPGA board (Efinix Trion T20). A 12-bit ADC samples the input and the output of the follower, the FPGA works out the peak-to-peak values and divides them.

![The card on the TriPi board, showing a gain of 0.948](images/card_on_tripi.jpg)

## What it does

1. A function generator feeds a 1 kHz, 1 Vpp sine into the card.
2. The signal passes through the source follower (a buffer, so its gain is slightly below 1).
3. An MCP3202 ADC reads the output (CH0) and the input (CH1) in turn over SPI.
4. The FPGA finds the peak-to-peak value of both channels over 20 ms windows and calculates `output / input`.
5. The result appears as, for example, `0.948`. Without an input signal the display shows `----`.
6. Pressing BTN2 changes the load from 10 kΩ to about 1 kΩ, and the gain drops a little.

## Results

Measured at 1 kHz with about 1 Vpp at the input:

| Load | LTspice | Oscilloscope | Card display |
|---|---|---|---|
| 10 kΩ | 0.976 | 0.952 | **0.948** |
| about 1 kΩ | 0.954 | 0.913 | **0.910** |

The card and the oscilloscope agree to within 0.5 %.

![Oscilloscope: 10 kΩ load on the left, about 1 kΩ on the right](images/scope_10k_and_1k.jpg)

*Yellow: input, blue: output. Left: 10 kΩ load. Right: about 1 kΩ load.*

| DC point | LTspice | Measured |
|---|---|---|
| Supply | 3.300 V | 3.304 V |
| Gate of Q1 | 2.880 V | 2.853 V |
| Source of Q1 (TP2) | 1.511 V | 1.636 V |

The input resistance is about 48 kΩ by calculation and simulation. I did not measure it on the card.

## Hardware

![Schematic](images/schematic.png)

| PCB layout | 3D view |
|---|---|
| ![PCB layout](images/pcb_layout.png) | ![3D view](images/pcb_3d.png) |

- 65 × 56 mm, 2 copper layers with a ground pour on both, 0805 parts for hand soldering
- Q1 is the source follower. R5 (10 kΩ) is always connected; Q2 adds R6 (1.1 kΩ) in parallel when `ctrl0` = 1
- C3, R8 and R9 shift the input signal to 1.65 V, because the ADC cannot read negative voltages
- Every line to the FPGA has a 100 Ω series resistor
- 3.3 V only. The 5 V header pins are not connected

The `BOS` label next to R4 on the board is Turkish for "empty": R4 is not fitted.

### Pins

| Signal | Header pin | FPGA pin | | Signal | Header pin | FPGA pin |
|---|---|---|---|---|---|---|
| `clk` (50 MHz) | – | GPIOR_157 | | `seg_a` | 29 | GPIOR_129 |
| `btn2_n` | – | GPIOL_65 | | `seg_b` | 31 | GPIOR_133 |
| `led3` | – | GPIOR_150 | | `seg_c` | 33 | GPIOR_135 |
| `adc_cs_n` | 24 | GPIOR_123 | | `seg_d` | 37 | GPIOR_154 |
| `adc_sclk` | 23 | GPIOR_125 | | `seg_e` | 32 | GPIOR_132 |
| `adc_mosi` | 19 | GPIOR_116 | | `seg_f` | 36 | GPIOR_136 |
| `adc_miso` | 21 | GPIOR_122 | | `seg_g` | 38 | GPIOR_139 |
| `ctrl0` | 11 | GPIOR_84 | | `seg_dp` | 40 | GPIOR_155 |
| `dig0` (leftmost) | 10 | GPIOR_83 | | `dig2` | 16 | GPIOR_87 |
| `dig1` | 12 | GPIOR_86 | | `dig3` | 18 | GPIOR_113 |

## FPGA design

```
mcp3202_spi -> peak_detect (x2) -> av_calc -> average of 8 -> bin2bcd -> display_mux + seg7_decode
btn_toggle  -> ctrl0, led3
```

| Module | Job |
|---|---|
| `top` | Connects everything, averages 8 results |
| `mcp3202_spi` | SPI master (state machine), 781 kHz clock |
| `peak_detect` | Largest minus smallest sample in each 20 ms window |
| `av_calc` | Gain × 1000 using bit-by-bit division |
| `bin2bcd` | Splits the number into digits (double dabble) |
| `seg7_decode` | Digit to segments |
| `display_mux` | Scans the 4 digits at about 190 Hz |
| `btn_toggle` | Debounces BTN2 and toggles the load |

It uses 595 of 19,728 logic elements (3 %) and one multiplier. The timing report gives a maximum clock of 110.9 MHz; the design runs at 50 MHz.

## Tests

There are 7 self-checking testbenches with 56 checks in total. With [Icarus Verilog](https://steveicarus.github.io/iverilog/) installed:

```sh
sh fpga/run_tests.sh
```

`tb_top` simulates the whole system with a fake ADC and takes a minute or two. In ModelSim, compile everything in `fpga/src` and `fpga/tb`, then run for example `vsim work.tb_top`.

![ModelSim waveform of the full system test](images/modelsim_tb_top.png)

*The simulated circuit has a gain of 0.98, then 0.95 after the button press. The display follows: 979, then 964 (old and new results averaged together), 949 and 950. The code has since been translated to English, so some signal names in this picture differ from the current testbench.(av_gercek is now av_true, ekran_sayi is now display_num.)*

## Building it

1. **PCB:** send `hardware/gerber/source_follower_gerber.zip` to a PCB manufacturer, or open `hardware/kicad/source_follower.kicad_pro` in KiCad 10.
2. **FPGA:** open `fpga/efinity/gain_meter.xml` in Efinity (made with 2024.1), run the flow and load the `.bit` file over JTAG. JTAG loading is lost when the USB cable is unplugged.
3. **Simulation:** open `simulation/source_follower.asc` in LTspice. It comes with a simplified BSS138 model. The LTspice figures above were made with a more detailed model; the simplified one gives 0.976 and 0.955.

## Known issues

- The ground pads are hard to solder because the copper pour draws the heat away. On my card one end of R5 did not make contact at first, which left the 10 kΩ load disconnected.
- The top segment (`a`) of all four digits sometimes goes dark on my card. All digits share that line, so a loose joint on it is the likely cause. The displayed value is not affected.
- After a button press the first reading mixes results from both loads. Clearing the average on each press would fix this.
- The PNP digit drivers have no pull-up resistors on their bases, so the display lights up until the FPGA is configured. 47 kΩ pull-ups would help.

## Repository

```
fpga/src         Verilog modules
fpga/tb          testbenches
fpga/efinity     Efinity project and pin assignment          :)  M.E
hardware/kicad   schematic and PCB
hardware/gerber  production files
simulation       LTspice circuit
images           pictures used here
```

## About

I am Mehmet Elbaşı, an electronics and communication engineering student at Kocaeli University. This was my Digital Design course project in autumn 2026. The course set the circuit type, the main parts and the header pin map. I used Claude for help with this project (mostly with the Verilog code). I also talked with my friends about how to get started, and we shared ideas along the way.

Released under the [MIT License](LICENSE).
