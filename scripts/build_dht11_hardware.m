function build_dht11_hardware()
% BUILD_DHT11_HARDWARE Create a PWM model from the imported DHT11 model.
% The generated model is not deployed or hardware-tested.
root = fileparts(fileparts(mfilename('fullpath')));
srcdir = fullfile(root, 'DHT11Sensor');
source = fullfile(srcdir, 'DHT11Sensor_model.slx');
dest = fullfile(root, 'models', 'DHT11_PWM_Hardware.slx');
if ~isfile(source), error('Missing source model: %s', source); end
if isfile(dest) || bdIsLoaded('DHT11_PWM_Hardware')
    error('Destination model already exists or is loaded: %s. Preserve or rename it before rebuilding.', dest);
end
addpath(srcdir);
load_system(source);
save_system('DHT11Sensor_model', dest, 'SaveAsCopy', true);
load_system(dest);
mdl = 'DHT11_PWM_Hardware';
set_param(mdl, 'HardwareBoard', 'Arduino Uno', 'Solver', 'FixedStepDiscrete', ...
    'FixedStep', '2', 'StopTime', 'inf');
set_param([mdl '/DHT11Sensor_model'], 'SampleTime', '2');
add_block('simulink/Signal Attributes/Data Type Conversion', [mdl '/PWM_uint8'], ...
    'OutDataTypeStr', 'uint8', 'Position', [750 220 830 260]);
add_block('arduinolib/PWM', [mdl '/PWM_D9'], 'Position', [910 220 1000 260]);
set_param([mdl '/PWM_D9'], 'pinNumber', '9');
add_line(mdl, 'MATLAB Function/1', 'PWM_uint8/1', 'autorouting', 'on');
add_line(mdl, 'PWM_uint8/1', 'PWM_D9/1', 'autorouting', 'on');
save_system(mdl);
open_system(mdl);
fprintf('Created %s. Do not deploy until wiring and fan driver are checked.\n', dest);
end
