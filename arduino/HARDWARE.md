# Arduino Uno hardware bring-up

This project uses the Uno as an I/O demonstrator; it is not an AUTOSAR ECU.

## Connections

| Uno pin | Connection | Notes |
| --- | --- | --- |
| A0 | LM35 `Vout`, or 10 kOhm potentiometer wiper | Potentiometer ends go to 5 V and GND. |
| 5 V / GND | LM35 supply | LM35 flat face toward you: typically `Vs`, `Vout`, `GND`; confirm the part datasheet before wiring. |
| D2 | Fault push-button | Button to 5 V; 10 kOhm pull-down to GND. Pressing it simulates CAN loss. |
| D9 | MOSFET gate through a small series resistor | Use D9 only as a logic-level control signal. |
| D13 | Fault LED | Built-in LED or external LED with a current-limiting resistor. |

## Fan driver requirements

- Never connect the fan to an Uno GPIO or source fan current from the Uno 5 V rail.
- Use a logic-level N-channel MOSFET rated for the fan current, a gate pull-down resistor, and a suitable flyback path for the fan type.
- Power the fan from its specified external supply and connect that supply ground to Uno GND.
- Begin with the D9 LED test (`build_hw_test`) before attaching the MOSFET and fan.

## Bring-up order

1. Run `setup_project`, `build_model_swc`, then `build_hw_fan_swc` in MATLAB.
2. Verify block pins A0, D2, D9, and D13; build and deploy with the Arduino support package.
3. Start with `SENSOR_SRC = 1` and a potentiometer. Confirm PWM changes through the temperature thresholds.
4. Press D2 and verify D13 lights and D9 commands full duty.
5. Set `SENSOR_SRC = 0`, connect the LM35, and compare the displayed temperature with a reference thermometer.
6. Only after the above checks, connect the protected external fan driver.

The 10-second frozen-signal diagnostic is a simulation-oriented starting value. Validate and tune it using the actual sensor's noise and the expected temperature dynamics before relying on it in hardware.
