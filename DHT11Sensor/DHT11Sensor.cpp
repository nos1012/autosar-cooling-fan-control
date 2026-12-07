#include "DHT11Sensor.h"
#include "Arduino.h"
#include "DHT.h"

static DHT dht(2, DHT11);

void setupFunctionDHT11Sensor() {
    dht.begin();
}

void stepFunctionDHT11Sensor(float *Temperature, int size_vector_1) {
    (void)size_vector_1;
    *Temperature = dht.readTemperature();
}
