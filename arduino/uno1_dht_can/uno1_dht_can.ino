#include <SPI.h>
#include <mcp_can.h>
#include <SimpleDHT.h>

SimpleDHT11 dht(2);
MCP_CAN can(10);

void setup() {
  Serial.begin(115200);
  while (can.begin(MCP_ANY, CAN_125KBPS, MCP_8MHZ) != CAN_OK) {
    Serial.println("UNO1: LOI MCP2515");
    delay(1000);
  }
  if (can.setMode(MCP_NORMAL) != CAN_OK) Serial.println("UNO1: LOI MODE");
}

void loop() {
  byte t = 0, h = 0;
  int err = dht.read(&t, &h, NULL);
  byte data[3] = {0, 0, 0};
  if (err == SimpleDHTErrSuccess && t <= 50 && h <= 100) {
    data[0] = t; data[1] = h; data[2] = 1;
    Serial.print("Nhiet do: "); Serial.print(t);
    Serial.print(" C; Do am: "); Serial.print(h); Serial.print(" %; ");
  } else {
    Serial.print("LOI DHT11: "); Serial.print(err); Serial.print("; ");
  }
  byte rc = can.sendMsgBuf(0x100, 0, 3, data);
  Serial.println(rc == CAN_OK ? "CAN OK" : "CAN LOI");
  delay(2000);
}
