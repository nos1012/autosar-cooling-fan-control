#include <SPI.h>
#include <mcp_can.h>

MCP_CAN can(10);
const byte relayPin = 7;
const unsigned long canTimeout = 7000;
const unsigned long commandTimeout = 1500;
bool haveFrame = false;
bool canReady = false;
bool validSensor = false;
bool commandOn = true;
byte temperature = 0;
unsigned long lastFrame = 0;
unsigned long lastCommand = 0;
unsigned long lastReport = 0;
unsigned long lastInitAttempt = 0;

void setup() {
  digitalWrite(relayPin, LOW);
  pinMode(relayPin, OUTPUT);
  Serial.begin(115200);
  lastInitAttempt = millis() - 500;
}

void loop() {
  const unsigned long now = millis();
  if (!canReady && now - lastInitAttempt >= 500) {
    lastInitAttempt = now;
    canReady = can.begin(MCP_ANY, CAN_125KBPS, MCP_8MHZ) == CAN_OK &&
               can.setMode(MCP_NORMAL) == CAN_OK;
  }
  if (canReady && can.checkReceive() == CAN_MSGAVAIL) {
    unsigned long id = 0;
    byte size = 0;
    byte data[16] = {};
    if (can.readMsgBuf(&id, &size, data) == CAN_OK && id == 0x100 && size == 3) {
      temperature = data[0];
      validSensor = data[2] == 1 && temperature <= 50;
      haveFrame = true;
      lastFrame = now;
    }
  }
  while (Serial.available()) {
    const int command = Serial.read();
    if (command == 'F' || command == 'N') {
      commandOn = command == 'F';
      lastCommand = now;
    }
  }
  const bool canLost = !haveFrame || now - lastFrame >= canTimeout;
  const bool fanOn = canLost || !validSensor || now - lastCommand >= commandTimeout || commandOn;
  digitalWrite(relayPin, fanOn ? LOW : HIGH);

  if (now - lastReport >= 200) {
    lastReport = now;
    Serial.print(F("T,"));
    Serial.print(temperature);
    Serial.print(',');
    Serial.print(canLost ? 1 : validSensor ? 0 : 2);
    Serial.print(',');
    Serial.println(fanOn ? 1 : 0);
  }
}
