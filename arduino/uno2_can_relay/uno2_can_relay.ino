#include <SPI.h>
#include <mcp_can.h>
MCP_CAN can(10);
const byte RELAY = 7;
const byte TEMP_ON = 30, TEMP_OFF = 28;
const unsigned long TIMEOUT = 7000;
bool fan = true, received = false, fault = true;
unsigned long lastValid = 0;
void outputFan() { digitalWrite(RELAY, fan ? LOW : HIGH); }

void setup() {
  digitalWrite(RELAY, LOW); pinMode(RELAY, OUTPUT);
  Serial.begin(115200);
  while (can.begin(MCP_ANY, CAN_125KBPS, MCP_8MHZ) != CAN_OK) {
    Serial.println("LOI MCP: QUAT BAT"); delay(1000);
  }
  if (can.setMode(MCP_NORMAL) != CAN_OK) Serial.println("LOI CHE DO CAN");
  Serial.println("UNO2 SAN SANG; QUAT BAT CHO DU LIEU");
}

void loop() {
  if (can.checkReceive() == CAN_MSGAVAIL) {
    unsigned long id = 0; byte len = 0; byte data[16] = {0};
    byte rc = can.readMsgBuf(&id, &len, data);
    if (rc == CAN_OK && id == 0x100 && len == 3) {
      if (data[2] == 1 && data[0] <= 50 && data[1] <= 100) {
        received = true; lastValid = millis(); fault = false;
        if (data[0] >= TEMP_ON) fan = true;
        else if (data[0] <= TEMP_OFF) fan = false;
        outputFan();
        Serial.print("Nhiet do: "); Serial.print(data[0]);
        Serial.print(" C; Do am: "); Serial.print(data[1]);
        Serial.print(" %; Quat: "); Serial.println(fan ? "BAT" : "TAT");
      } else if (data[2] == 0) {
        fault = true; fan = true; outputFan(); Serial.println("LOI DHT11: QUAT BAT");
      }
    }
  }
  if (!received || (unsigned long)(millis() - lastValid) > TIMEOUT) {
    if (!fault) Serial.println("MAT CAN: QUAT BAT");
    fault = true; fan = true; outputFan();
  }
}
