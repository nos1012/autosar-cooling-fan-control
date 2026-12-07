# DHT11 and PWM fan demonstration

The existing `CoolingFanControl_SWC` and its recorded test results describe the LM35-based automotive simulation. They are retained unchanged. `build_dht11_demo` creates a separate room-temperature demonstration; it does not read a physical sensor or drive a fan.

```matlab
setup_project
build_dht11_demo
out = sim('DHT11_Fan_Demo');
plot(out.dht_temperature.Time, out.dht_temperature.Data)
figure; stairs(out.dht_duty_pct.Time, out.dht_duty_pct.Data)
```

The simulated temperature steps from 24 to 36 degrees C at 15 seconds. Expected duty changes from 0 to 100 percent. The controller uses rising thresholds 25, 28, 31 and 34 degrees C, falling thresholds 2 degrees lower, and duty levels 0, 30, 50, 75 and 100 percent. Invalid values outside 0–50 C or NaN command 100 percent and set a fault. These thresholds are demonstration assumptions, not an automotive calibration.

## Hardware integration still required

The imported `DHT11Sensor/` folder contains the user's R2026b IO Device Builder block and a model with temperature display and controller. To create a separate hardware model from it, run `setup_project; build_dht11_hardware`. This adds a uint8 conversion and PWM D9 and sets a 2 s sample time. The script refuses to overwrite an existing output model. This model has not yet been built or tested on hardware.

The imported driver sources are from Adafruit's [DHT sensor library](https://github.com/adafruit/DHT-sensor-library) and [Adafruit Unified Sensor](https://github.com/adafruit/Adafruit_Sensor); retain their license notices when distributing them. DHT11Sensor.cpp reads D2 and returns NaN on a failed read, which the supplied controller commands to full PWM. Verify this on the actual board. Normal desktop simulation does not read the sensor; the generated System object currently outputs zero in MATLAB simulation.

- The DHT11 output is digital, not an analog voltage: do not connect its data pin to the LM35 ADC model. Connect the three labeled pins VCC, GND and DATA according to the actual module. D2 is the planned data pin.
- Create or install a DHT11 Simulink block compatible with the MATLAB release. MathWorks documents an [IO Device Builder DHT11 example](https://www.mathworks.com/help/simulink/supportpkg/arduino_ref/dht11-relative-humidity-temperature-io-device-builder.html). Check the deployed block's sample time, output units, and how it signals timeout/checksum errors. Feed a trustworthy validity signal into the controller; a plausible stale reading alone cannot establish sensor health.
- The present simulation uses a Step source. It is not a hardware interface and must not be treated as an on-board test. Integrate and test the sensor block separately before deployment.
- Drive the 12 V fan via a suitable logic-level MOSFET driver and separate 12 V DC supply, with the grounds connected as required by the selected driver. A mechanical relay cannot provide PWM speed control. Do not use mains voltage on the module. Verify the fan's current, starting duty and behavior with PWM before use.
- A frozen integer temperature is normal for a stable or slowly changing DHT11. Do not reuse the old 10-second flat-line diagnostic; use the driver's explicit communication timeout/error status instead.
- The two-wire fan's actual speed and fail-safe behavior have not been measured. A 100 percent command cannot guarantee a failed or unpowered fan is turning.
