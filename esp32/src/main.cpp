#include <HardwareSerial.h>

HardwareSerial SerialPort(2);

// command = 1 (LED), data = 4 bit thấp
const uint8_t patterns[] = {
    0x11, // 0001 → LED0
    0x12, // 0010 → LED1
    0x14, // 0100 → LED2
    0x18, // 1000 → LED3
    0x13, // 0011 → LED0+LED1
    0x15, // 0101 → LED0+LED2
    0x1F, // 1111 → all ON
    0x10  // 0000 → all OFF
};

void setup() {
    Serial.begin(115200);
    Serial.println("ESP32 UART Transmitter Starting...");

    SerialPort.begin(115200, SERIAL_8N1, 16, 17);

    delay(1000);
    Serial.println("Sending COMMAND patterns to FPGA...");
}

void loop() {
    for (int i = 0; i < sizeof(patterns)/sizeof(patterns[0]); i++) {
        SerialPort.write(patterns[i]);

        Serial.print("Sent: 0x");
        Serial.println(patterns[i], HEX);

        delay(1000);
    }
}