# ESP32-to-FPGA UART LED Controller

![FPGA](https://img.shields.io/badge/FPGA-Xilinx-red?logo=xilinx)
![ESP32](https://img.shields.io/badge/ESP32-Espressif-red?logo=espressif&logoColor=white)
![HDL](https://img.shields.io/badge/HDL-Verilog-blue)
![UART](https://img.shields.io/badge/UART-115200_8N1-orange)

A compact embedded + FPGA system demonstrating UART communication from an ESP32 microcontroller to an FPGA, where received command bytes are decoded in hardware to control LEDs.

## Overview

This project implements a complete one-way serial communication path:

```text
ESP32 → UART TX → FPGA UART RX → Command Decoder → LEDs
```

The ESP32 periodically sends 8-bit command frames over UART. The FPGA receives each byte using a custom Verilog UART receiver, decodes the command field, and updates four LED outputs based on the received data.

This project demonstrates a practical hardware/software interface commonly used in embedded systems: a microcontroller sends control data over a simple serial link, while FPGA logic performs deterministic, cycle-accurate decoding and output control.

![System Architecture Diagram](docs/system_architecture.png)

> _Diagram description: draw the full system architecture showing the ESP32, UART TX line, FPGA, `uart_rx`, `command_decoder`, and LEDs. Show the UART signal moving from ESP32 TX to FPGA RX, then through the receiver and decoder blocks to the LED outputs._

## Highlights

- Custom UART receiver implemented in Verilog
- ESP32 firmware using UART2 through `HardwareSerial`
- Simple command protocol using upper/lower nibbles
- FPGA-side command decoding and LED control
- Demonstrates embedded firmware + digital logic integration
- Suitable for FPGA learning, portfolio review, and hardware communication demos

## Why This Project Matters

UART is one of the most common interfaces in embedded systems because it is simple, low-cost, and widely supported. Implementing the receiver directly in FPGA logic demonstrates how serial protocols are built from timing, synchronization, finite state machines, and bit-level sampling.

This project is intentionally small, but it captures important real-world concepts: asynchronous input handling, clock-cycle timing, protocol design, hardware/software partitioning, and clean module integration.

### Data Flow

1. **ESP32 Firmware** sends predefined 8-bit command bytes through UART2.
2. **FPGA UART RX** samples the asynchronous UART input and reconstructs the byte.
3. **Command Decoder** interprets the upper nibble as a command and the lower nibble as LED data.
4. **LED Outputs** update according to the decoded 4-bit LED state.

### Block Responsibilities

| Block               | Responsibility                                            |
| ------------------- | --------------------------------------------------------- |
| ESP32 firmware      | Generates and transmits command bytes over UART           |
| UART line           | Carries asynchronous serial data from ESP32 TX to FPGA RX |
| `uart_rx.v`         | Receives UART frames and reconstructs 8-bit data          |
| `command_decoder.v` | Decodes command/data fields and drives LED state          |
| `uart_top.v`        | Connects the receiver, decoder, and top-level I/O         |

## Hardware Setup

### ESP32 UART Pins

The firmware uses `HardwareSerial` on UART2:

| ESP32 Signal | GPIO   | Direction | Connects To                             |
| ------------ | ------ | --------- | --------------------------------------- |
| UART2 TX     | GPIO17 | Output    | FPGA UART RX                            |
| UART2 RX     | GPIO16 | Input     | Not required for current one-way design |
| GND          | GND    | Reference | FPGA GND                                |

### FPGA Connection

| FPGA Signal   | Description                      |
| ------------- | -------------------------------- |
| `clk`         | 50 MHz system clock              |
| `rst_n`       | Active-low reset                 |
| `uart_rx`     | UART receive input from ESP32 TX |
| `led0`-`led3` | LED outputs                      |

### Voltage Note

Both the ESP32 UART pins and most FPGA development board I/O banks operate at **3.3V logic**. Ensure the FPGA I/O bank connected to the ESP32 is configured for 3.3V signaling.

Do not connect 5V UART signals directly to the ESP32 or FPGA.

### Wiring Summary

![System Diagram](docs/diagram.png)

The current design is one-way only, so FPGA-to-ESP32 UART TX is not required.

## Schematic

![Schematic](docs/schematic.png)

> _Diagram description: draw the hardware schematic showing ESP32 GPIO17 connected to the FPGA `uart_rx` pin, common GND between boards, FPGA clock/reset inputs, and LED output connections. Label all signal names and voltage level as 3.3V logic._

Minimum wiring required:

| Connection | Purpose |
| ---------- | ------- |
| ESP32 GPIO17 → FPGA `uart_rx` | UART data from ESP32 to FPGA |
| ESP32 GND → FPGA GND | Shared reference for UART signaling |
| FPGA `led0`-`led3` → LEDs | Visual output driven by decoded command data |

## UART Configuration

| Parameter    | Value  |
| ------------ | ------ |
| Baud rate    | 115200 |
| Frame format | 8N1    |
| Data bits    | 8      |
| Parity       | None   |
| Stop bits    | 1      |
| FPGA clock   | 50 MHz |

The FPGA receiver calculates the number of FPGA clock cycles per UART bit:

```verilog
CLKS_PER_BIT = CLK_FREQ / BAUD_RATE
```

With a 50 MHz clock and 115200 baud, each UART bit lasts approximately 434 FPGA clock cycles. The receiver waits half a bit period after detecting the start bit to align sampling near the center of each UART bit.

## UART Timing

A UART frame is transmitted LSB-first and contains one start bit, eight data bits, and one stop bit:

```text
Idle  Start   D0   D1   D2   D3   D4   D5   D6   D7   Stop  Idle
High    0     b0   b1   b2   b3   b4   b5   b6   b7    1    High
```

The FPGA samples near the middle of each bit period to avoid transitions near bit boundaries.

![UART Timing Diagram](docs/uart_data_frame.png)

> _Diagram description: draw a UART timing waveform showing the idle-high line, start bit, 8 data bits, stop bit, and sampling points at the middle of each bit period._

## Timing Considerations

- The UART RX input is asynchronous to the FPGA clock and must be synchronized before use.
- The receiver samples the start bit after half a bit period to align subsequent samples to bit centers.
- `CLKS_PER_BIT` defines the sampling interval and depends on both the FPGA clock and UART baud rate.
- Baud-rate mismatch between ESP32 and FPGA must remain small enough that sampling does not drift outside the bit center over a full frame.
- Reset behavior should place the UART receiver in `IDLE` and LED outputs in a known state.

## FPGA Design

### `uart_rx.v`

The UART receiver implements the serial receive path in Verilog.

Key design elements:

- **FSM states:** `IDLE`, `START`, `DATA`, `STOP`
- **Input synchronizer:** reduces metastability risk from the asynchronous UART RX signal
- **Start-bit detection:** waits for a falling edge indicating the UART start bit
- **Half-bit alignment:** samples the start bit after half a bit period
- **Data sampling:** samples 8 data bits at one-bit intervals, LSB first
- **Stop-bit validation:** accepts the byte only when the stop bit is high

![UART RX FSM Diagram](docs/uart_rx_fsm.png)

> _Diagram description: draw the UART RX finite state machine with states `IDLE`, `START`, `DATA`, and `STOP`. Include transitions for start-bit detection, valid/invalid start bit, bit counter progression, stop-bit validation, and mark the bit sampling points._

In the modular top-level design, the receiver provides received byte data and a valid pulse to downstream logic.

### `command_decoder.v`

The command decoder interprets each received byte as:

```text
[7:4] = command
[3:0] = LED data
```

Only command `0x1` currently controls LEDs:

```text
0x1N -> update LEDs with N[3:0]
```

Examples:

- `0x11` turns on LED0
- `0x12` turns on LED1
- `0x1F` turns on all LEDs
- `0x10` turns all LEDs off

Unknown commands are ignored and the previous LED state is preserved.

### `uart_top.v`

The top-level FPGA module integrates the UART receiver and command decoder:

```text
uart_rx.v -> rx_data/rx_valid -> command_decoder.v -> led[3:0]
```

It maps the decoded 4-bit LED bus to individual FPGA LED pins:

```verilog
assign {led3, led2, led1, led0} = led;
```

## Design Trade-offs

| Design Choice                     | Benefit                                  | Trade-off                                         |
| --------------------------------- | ---------------------------------------- | ------------------------------------------------- |
| One-way UART link                 | Simple wiring and easy bring-up          | No FPGA-to-ESP32 acknowledgment path              |
| Fixed baud rate                   | Small and deterministic receiver logic   | Requires matching firmware and FPGA configuration |
| 4-bit command / 4-bit data format | Easy to decode and extend                | Limited payload size per byte                     |
| LED update on valid command only  | Predictable output behavior              | Unknown commands are silently ignored             |
| Custom Verilog UART RX            | Demonstrates digital design fundamentals | More verification effort than using vendor IP     |

## ESP32 Firmware

The ESP32 firmware is built with [PlatformIO](https://platformio.org/) using the Arduino framework. It uses UART2 via `HardwareSerial` to transmit command bytes to the FPGA:

```cpp
HardwareSerial SerialPort(2);
SerialPort.begin(115200, SERIAL_8N1, 16, 17);
```

### ESP32 UART TX Operation

The ESP32 acts as the transmitter in this one-way communication link. GPIO17 is configured as UART2 TX and continuously sends 8-bit command frames to the FPGA at 115200 baud. Each frame is serialized by the ESP32 hardware UART peripheral into a standard 8N1 format (start bit, 8 data bits LSB-first, stop bit) before being driven onto the TX line.

![ESP32 UART TX](docs/uart_tx_esp32.png)

The firmware loops through a predefined list of command bytes, sending one byte per second to the FPGA:

```cpp
const uint8_t patterns[] = {
    0x11, // LED0
    0x12, // LED1
    0x14, // LED2
    0x18, // LED3
    0x13, // LED0 + LED1
    0x15, // LED0 + LED2
    0x1F, // all LEDs on
    0x10  // all LEDs off
};
```

Each byte follows this protocol:

```text
upper 4 bits = command
lower 4 bits = LED state
```

## Command Protocol

The command byte is split into a 4-bit command field and a 4-bit payload field:

```text
Bit:   7   6   5   4   3   2   1   0
     +---------------+---------------+
     |    Command    |   LED Data    |
     +---------------+---------------+
        rx_data[7:4]    rx_data[3:0]
```


![Command Protocol Diagram](docs/command_format.png)

> _Diagram description: draw an 8-bit command frame split into `[7:4] command` and `[3:0] LED data`. Show an example such as `0x1F`, where command `0x1` selects LED control and data `0xF` turns on all LEDs._

| Byte   | Command | LED Data | Result           |
| ------ | ------- | -------- | ---------------- |
| `0x10` | `0x1`   | `0000`   | All LEDs off     |
| `0x11` | `0x1`   | `0001`   | LED0 on          |
| `0x12` | `0x1`   | `0010`   | LED1 on          |
| `0x14` | `0x1`   | `0100`   | LED2 on          |
| `0x18` | `0x1`   | `1000`   | LED3 on          |
| `0x13` | `0x1`   | `0011`   | LED0 and LED1 on |
| `0x15` | `0x1`   | `0101`   | LED0 and LED2 on |
| `0x1F` | `0x1`   | `1111`   | All LEDs on      |

Example:

```text
0x1F = 0001_1111
       ^^^^ ^^^^
       cmd  LED state
```

`0x1F` uses command `0x1` and LED data `0xF`, so all four LEDs turn on.

## How It Works

![Data Flow Diagram](docs/data_flow.png)

> _Diagram description: draw the step-by-step flow from ESP32 firmware sending a byte, through UART serialization, FPGA UART reception, command decoding, and final LED update._

1. The ESP32 writes a command byte using UART2.
2. UART serializes the byte into start bit, 8 data bits, and stop bit.
3. The FPGA detects the falling edge of the start bit on `uart_rx`.
4. The UART receiver waits half a bit period to align sampling to the bit center.
5. The FPGA samples all 8 data bits at the configured baud rate.
6. The stop bit is checked to confirm a valid UART frame.
7. The received byte is passed to the command decoder.
8. If the upper nibble is `0x1`, the lower nibble updates the LED outputs.

## Simulation / Testing

The UART receiver can be verified with a Verilog testbench that drives `uart_rx` using UART timing for 115200 baud.

Recommended checks:

- Confirm start-bit detection from idle-high UART line
- Verify sampling occurs near the center of each bit
- Send known bytes such as `0x11`, `0x1F`, and `0x10`
- Inspect `rx_data`, `rx_valid`, and LED outputs in a waveform viewer
- Test invalid stop-bit behavior to confirm bad frames are rejected

A typical waveform should show:

```text
uart_rx:  start  d0 d1 d2 d3 d4 d5 d6 d7  stop
rx_data:                       valid byte
rx_valid:                      single-cycle pulse
led[3:0]:                      updated LED state
```

## Folder Structure

```text
.
├── esp32/
│   ├── platformio.ini
│   └── src/
│       └── main.cpp
├── fpga/
│   ├── uart_rx.v
│   ├── command_decoder.v
│   └── uart_top.v
├── docs/
├── LICENSE
└── README.md
```

### Directory Purpose

| Path     | Description                                                    |
| -------- | -------------------------------------------------------------- |
| `esp32/` | ESP32 firmware project using PlatformIO                        |
| `fpga/`  | Verilog source files for UART receive and LED command decoding |
| `docs/`  | Diagrams and supporting documentation assets                   |

## How to Run

### 1. Flash the ESP32

#### Prerequisites

- [PlatformIO CLI](https://docs.platformio.org/en/latest/core/installation/index.html) or [PlatformIO IDE](https://platformio.org/install/ide) (VS Code extension)
- USB cable connected to the ESP32 development board

#### Project Configuration

The PlatformIO project is pre-configured in `esp32/platformio.ini`:

```ini
[env:esp32dev]
platform = espressif32
board = esp32dev
framework = arduino
monitor_speed = 115200
```

#### Build, Upload, and Monitor

Using PlatformIO CLI from the project root:

```bash
cd esp32
pio run                    # Build the firmware
pio run --target upload    # Upload to ESP32
pio device monitor         # Open serial monitor (115200 baud)
```

Or build and upload in one step:

```bash
cd esp32
pio run --target upload && pio device monitor
```

> **Using PlatformIO IDE (VS Code):** Open the `esp32/` folder in VS Code with the PlatformIO extension installed. Use the toolbar buttons at the bottom: **Build** (✓), **Upload** (→), and **Serial Monitor** (plug icon).

The serial monitor should show transmitted command bytes:

```text
ESP32 UART Transmitter Starting...
Sending COMMAND patterns to FPGA...
Sent: 0x11
Sent: 0x12
...
```

#### Troubleshooting

| Issue | Solution |
| ----- | -------- |
| Upload port not detected | Check USB connection; install [CP210x](https://www.silabs.com/developers/usb-to-uart-bridge-vcp-drivers) or [CH340](http://www.wch-ic.com/downloads/CH341SER_ZIP.html) USB driver |
| Upload fails with timeout | Hold the **BOOT** button on ESP32 during upload |
| Serial monitor shows garbage | Verify `monitor_speed = 115200` matches the firmware baud rate |

### 2. Build and Program the FPGA

1. Create or open an FPGA project in your vendor toolchain.
2. Add the Verilog sources from `fpga/`.
3. Set `uart_top.v` as the top-level module.
4. Assign pins for:
   - 50 MHz clock
   - active-low reset
   - UART RX input
   - LED outputs
5. Synthesize, implement, generate the bitstream, and program the FPGA.

### 3. Connect Hardware

Connect ESP32 UART2 TX to the FPGA UART RX input and connect both grounds. After programming both devices, the FPGA LEDs should cycle through the command patterns sent by the ESP32.

## Key Learning Points

- Implementing UART receive logic directly in FPGA fabric
- Designing finite state machines for serial protocols
- Sampling asynchronous serial data using clock-cycle timing
- Using synchronizers to reduce metastability risk
- Building a simple command protocol between firmware and digital logic
- Integrating embedded software with FPGA hardware behavior

## Future Improvements

- Add FPGA UART TX for bidirectional ESP32 communication
- Generate an `rx_valid` pulse from the UART receiver for cleaner module boundaries
- Add checksum or CRC validation for more robust command frames
- Expand the command set for sensors, LCDs, PWM, or register control
- Add a self-checking Verilog testbench
- Add timing constraints and board-specific pin constraint files

## License

See [LICENSE](LICENSE) for license information.
