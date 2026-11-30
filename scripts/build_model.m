function build_model()
% BUILD_MODEL  Sinh khung model Simulink "CoolingFanControl"
%   ECU1 (Engine) -> CAN (mo phong) -> ECU2 (FanController) -> FanPlant -> Monitoring
%   HW_MODE = 0 : mo phong thuan Simulink
%   HW_MODE = 1 : lay nhiet do tu Arduino Uno A0, xuat PWM ra D9 (khi build xuong board)
% Chay:  build_model   roi   sim('CoolingFanControl')

mdl = 'CoolingFanControl';
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl); open_system(mdl);
assignin('base', 'HW_MODE', 0);
set_param(mdl, 'Solver', 'ode1', 'FixedStep', '0.01', 'StopTime', '200');

% ---- 5 subsystem + feedback delay ----
mk(mdl, 'Engine', [60 80 220 160]);
mk(mdl, 'CAN',    [300 80 460 160]);
mk(mdl, 'Ctrl',   [540 80 700 160]);
mk(mdl, 'Plant',  [780 80 940 160]);
mk(mdl, 'Mon',    [540 260 700 340]);
add_block('simulink/Discrete/Unit Delay', [mdl '/FanDelay'], ...
    'SampleTime', '0.01', 'InitialCondition', '0', 'Position', [780 200 840 230]);

buildEngine([mdl '/Engine']);
buildCAN   ([mdl '/CAN']);
buildCtrl  ([mdl '/Ctrl']);
buildPlant ([mdl '/Plant']);
buildMon   ([mdl '/Mon']);

% ---- noi day top-level ----
ln(mdl, 'Engine/1', 'CAN/1');
ln(mdl, 'CAN/1',    'Ctrl/1');   % T_rx
ln(mdl, 'CAN/2',    'Ctrl/2');   % valid
ln(mdl, 'CAN/3',    'Ctrl/3');   % can_ok
ln(mdl, 'Ctrl/1',   'Plant/1');  % PWM_cmd
ln(mdl, 'Plant/1',  'FanDelay/1');
ln(mdl, 'FanDelay/1', 'Engine/1');  % vong kin (Unit Delay chong algebraic loop)
ln(mdl, 'Engine/1', 'Mon/1');
ln(mdl, 'Ctrl/1',   'Mon/2');
ln(mdl, 'Plant/1',  'Mon/3');
ln(mdl, 'Ctrl/2',   'Mon/4');    % fault

try, Simulink.BlockDiagram.arrangeSystem(mdl); catch, end
save_system(mdl, fullfile(modelsDir(), mdl));
fprintf('Da tao model %s. Chay sim(''%s'') de thu.\n', mdl, mdl);
end

% =====================================================================
function buildEngine(s)
addIn(s, 'Fan_Speed_fb', 1, [20 40]);
add(s, 'simulink/Sources/Constant', 'Tbase', [20 100], 'Value', '110');
add(s, 'simulink/Sources/Step', 'Load', [20 160], 'Time', '40', 'Before', '0', 'After', '8');
add(s, 'simulink/Math Operations/Gain', 'Kfan', [100 40], 'Gain', '40');
add(s, 'simulink/Math Operations/Sum', 'Sum_Tss', [200 100], 'Inputs', '++-');
add(s, 'simulink/Math Operations/Sum', 'Sum_Err', [300 100], 'Inputs', '+-');
add(s, 'simulink/Math Operations/Gain', 'InvTau', [380 100], 'Gain', '1/30');
add(s, 'simulink/Continuous/Integrator', 'Thermal', [460 100], 'InitialCondition', '85');
add(s, 'simulink/Sources/Band-Limited White Noise', 'Noise', [460 180], 'Cov', '0.01', 'Ts', '0.1');
add(s, 'simulink/Math Operations/Sum', 'Sum_Meas', [560 110], 'Inputs', '++');
add(s, 'simulink/Discontinuities/Saturation', 'Sat_T', [640 110], 'UpperLimit', '150', 'LowerLimit', '-40');
add(s, 'simulink/Sources/Constant', 'HW_MODE', [640 220], 'Value', 'HW_MODE');
add(s, 'simulink/Signal Routing/Switch', 'Src_Select', [740 120], 'Criteria', 'u2 ~= 0');
addOut(s, 'T_meas', 1, [840 130]);

% Nhanh phan cung: Arduino Analog Input A0 -> do ADC sang do C
add(s, 'simulink/Signal Attributes/Data Type Conversion', 'ADC_dbl', [600 340], 'OutDataTypeStr', 'double');
add(s, 'simulink/Math Operations/Gain', 'ADC_to_C', [640 300], 'Gain', '100/1023');
add(s, 'simulink/Math Operations/Bias', 'ADC_Offset', [720 300], 'Bias', '20');
ok = tryAdd('arduinolib/Analog Input', [s '/Arduino_AI'], [560 300]);
if ok
    try, set_param([s '/Arduino_AI'], 'Pin', '0'); catch, ...
        warning('Kiem tra tham so chan cua block Analog Input (can A0).'); end
    ln(s, 'Arduino_AI/1', 'ADC_dbl/1');
else
    add(s, 'simulink/Sources/Constant', 'Arduino_AI', [560 300], 'Value', '0');
    ln(s, 'Arduino_AI/1', 'ADC_dbl/1');
end
ln(s, 'ADC_dbl/1', 'ADC_to_C/1');
ln(s, 'ADC_to_C/1', 'ADC_Offset/1');

ln(s, 'Fan_Speed_fb/1', 'Kfan/1');
ln(s, 'Tbase/1', 'Sum_Tss/1');
ln(s, 'Load/1',  'Sum_Tss/2');
ln(s, 'Kfan/1',  'Sum_Tss/3');
ln(s, 'Sum_Tss/1', 'Sum_Err/1');
ln(s, 'Thermal/1', 'Sum_Err/2');
ln(s, 'Sum_Err/1', 'InvTau/1');
ln(s, 'InvTau/1',  'Thermal/1');
ln(s, 'Thermal/1', 'Sum_Meas/1');
ln(s, 'Noise/1',   'Sum_Meas/2');
ln(s, 'Sum_Meas/1', 'Sat_T/1');
ln(s, 'ADC_Offset/1', 'Src_Select/1');   % HW
ln(s, 'HW_MODE/1',    'Src_Select/2');
ln(s, 'Sat_T/1',      'Src_Select/3');   % SIM
ln(s, 'Src_Select/1', 'T_meas/1');
end

% =====================================================================
function buildCAN(s)
addIn(s, 'T_meas', 1, [20 40]);
add(s, 'simulink/Discrete/Zero-Order Hold', 'Ts_Sample', [100 40], 'SampleTime', '0.1');
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'PackTemp', [200 40]);
add(s, 'simulink/Discrete/Unit Delay', 'Bus_Delay', [320 40], ...
    'SampleTime', '0.1', 'InitialCondition', 'zeros(8,1)');
add(s, 'simulink/Sources/Step', 'CAN_Loss', [20 160], 'Time', '120', 'Before', '0', 'After', '1');
add(s, 'simulink/Logic and Bit Operations/Logical Operator', 'Not_Loss', [100 160], 'Operator', 'NOT');
add(s, 'simulink/Discrete/Zero-Order Hold', 'Ts_Event', [200 160], 'SampleTime', '0.1');
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'CanRx', [440 90]);
addOut(s, 'T_rx',   1, [580 60]);
addOut(s, 'valid',  2, [580 100]);
addOut(s, 'can_ok', 3, [580 140]);

setCode([s '/PackTemp'], [ ...
'function data = PackTemp(temp)' newline ...
'% Frame CAN ID 0x100, 8 byte: byte1-2 = (T+40)*10, big-endian' newline ...
'raw = uint16(max(0, min(65534, round((temp + 40) * 10))));' newline ...
'data = zeros(8,1,''uint8'');' newline ...
'data(1) = uint8(bitshift(raw, -8));' newline ...
'data(2) = uint8(bitand(raw, uint16(255)));' newline ...
'end' newline]);

setCode([s '/CanRx'], [ ...
'function [T_rx, valid, can_ok] = CanRx(data, rx_event)' newline ...
'% Giai ma frame + watchdog 300 ms (3 chu ky 100 ms)' newline ...
'persistent T cnt v' newline ...
'if isempty(T), T = 85; cnt = uint16(0); v = true; end' newline ...
'if rx_event' newline ...
'    raw = double(data(1))*256 + double(data(2));' newline ...
'    v = raw ~= 65535;' newline ...
'    if v, T = raw/10 - 40; end' newline ...
'    cnt = uint16(0);' newline ...
'else' newline ...
'    if cnt < 60000, cnt = cnt + 1; end' newline ...
'end' newline ...
'T_rx = T; valid = v; can_ok = cnt < 3;' newline ...
'end' newline]);

ln(s, 'T_meas/1', 'Ts_Sample/1');
ln(s, 'Ts_Sample/1', 'PackTemp/1');
ln(s, 'PackTemp/1', 'Bus_Delay/1');
ln(s, 'Bus_Delay/1', 'CanRx/1');
ln(s, 'CAN_Loss/1', 'Not_Loss/1');
ln(s, 'Not_Loss/1', 'Ts_Event/1');
ln(s, 'Ts_Event/1', 'CanRx/2');
ln(s, 'CanRx/1', 'T_rx/1');
ln(s, 'CanRx/2', 'valid/1');
ln(s, 'CanRx/3', 'can_ok/1');
end

% =====================================================================
function buildCtrl(s)
addIn(s, 'T_rx',   1, [20 40]);
addIn(s, 'valid',  2, [20 80]);
addIn(s, 'can_ok', 3, [20 120]);
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'FanControl', [140 60]);
add(s, 'simulink/Discontinuities/Rate Limiter', 'PWM_Slew', [280 40], ...
    'RisingSlewLimit', '1000', 'FallingSlewLimit', '-10');
add(s, 'simulink/Discontinuities/Saturation', 'Sat_PWM', [380 40], 'UpperLimit', '100', 'LowerLimit', '0');
add(s, 'simulink/Signal Attributes/Data Type Conversion', 'Fault_dbl', [280 100], 'OutDataTypeStr', 'double');
addOut(s, 'PWM_cmd', 1, [480 50]);
addOut(s, 'fault',   2, [480 110]);

setCode([s '/FanControl'], [ ...
'function [pwm, fault] = FanControl(temp, valid, can_ok)' newline ...
'persistent level' newline ...
'if isempty(level), level = 0; end' newline ...
'up   = [85 90 95 100];' newline ...
'down = up - 3;            % hysteresis 3 C' newline ...
'duty = [0 30 50 75 100];' newline ...
'fault = uint8(0);' newline ...
'pwm = 0;' newline ...
'if ~can_ok' newline ...
'    fault = uint8(1); pwm = 100; return;   % mat CAN: chay an toan' newline ...
'end' newline ...
'if ~valid || temp < -40 || temp > 150' newline ...
'    fault = uint8(2); pwm = 100; return;   % cam bien loi' newline ...
'end' newline ...
'if level < 4 && temp >= up(level+1),  level = level + 1; end' newline ...
'if level > 0 && temp <  down(level),  level = level - 1; end' newline ...
'pwm = duty(level+1);' newline ...
'end' newline]);

ln(s, 'T_rx/1', 'FanControl/1');
ln(s, 'valid/1', 'FanControl/2');
ln(s, 'can_ok/1', 'FanControl/3');
ln(s, 'FanControl/1', 'PWM_Slew/1');
ln(s, 'PWM_Slew/1', 'Sat_PWM/1');
ln(s, 'Sat_PWM/1', 'PWM_cmd/1');
ln(s, 'FanControl/2', 'Fault_dbl/1');
ln(s, 'Fault_dbl/1', 'fault/1');
end

% =====================================================================
function buildPlant(s)
addIn(s, 'PWM_cmd', 1, [20 60]);
add(s, 'simulink/Math Operations/Gain', 'Duty', [120 40], 'Gain', '0.01');
add(s, 'simulink/Continuous/Transfer Fcn', 'FanDynamics', [220 40], ...
    'Numerator', '1', 'Denominator', '[1.5 1]');
addOut(s, 'Fan_Speed', 1, [340 50]);

% Nhanh phan cung: PWM 0..100% -> 0..255 -> Arduino PWM (D9)
add(s, 'simulink/Math Operations/Gain', 'To8bit', [120 140], 'Gain', '2.55');
add(s, 'simulink/Signal Attributes/Data Type Conversion', 'ToUint8', [220 140], 'OutDataTypeStr', 'uint8');
ok = tryAdd('arduinolib/PWM', [s '/Arduino_PWM'], [320 140]);
if ok
    try, set_param([s '/Arduino_PWM'], 'Pin', '9'); catch, ...
        warning('Kiem tra tham so chan cua block PWM (can D9).'); end
else
    add(s, 'simulink/Sinks/Terminator', 'Arduino_PWM', [320 140]);
end

ln(s, 'PWM_cmd/1', 'Duty/1');
ln(s, 'Duty/1', 'FanDynamics/1');
ln(s, 'FanDynamics/1', 'Fan_Speed/1');
ln(s, 'PWM_cmd/1', 'To8bit/1');
ln(s, 'To8bit/1', 'ToUint8/1');
ln(s, 'ToUint8/1', 'Arduino_PWM/1');
end

% =====================================================================
function buildMon(s)
names = {'T_meas', 'PWM_cmd', 'Fan_Speed', 'fault'};
add(s, 'simulink/Sinks/Scope', 'Scope', [300 60 340 160], 'NumInputPorts', '4');
for k = 1:4
    y = 20 + 60*(k-1);
    addIn(s, names{k}, k, [20 y]);
    add(s, 'simulink/Sinks/To Workspace', ['Log_' names{k}], [140 y 220 y+30], ...
        'VariableName', ['log_' names{k}], 'SaveFormat', 'Timeseries');
    ln(s, [names{k} '/1'], ['Log_' names{k} '/1']);
    ln(s, [names{k} '/1'], ['Scope/' num2str(k)]);
end
add(s, 'simulink/Logic and Bit Operations/Compare To Constant', 'OverTemp', [140 280], ...
    'relop', '>', 'const', '105');
add(s, 'simulink/Sinks/To Workspace', 'Log_overtemp', [260 280 340 310], ...
    'VariableName', 'log_overtemp', 'SaveFormat', 'Timeseries');
ln(s, 'T_meas/1', 'OverTemp/1');
ln(s, 'OverTemp/1', 'Log_overtemp/1');
end

% ===================== helper ========================================
function mk(sys, name, pos)
add_block('built-in/SubSystem', [sys '/' name], 'Position', pos);
end

function add(sys, lib, name, pos, varargin)
if numel(pos) == 2, pos = [pos(1) pos(2) pos(1)+60 pos(2)+30]; end
add_block(lib, [sys '/' name], 'Position', pos, varargin{:});
end

function addIn(sys, name, port, pos)
add_block('simulink/Sources/In1', [sys '/' name], 'Port', num2str(port), ...
    'Position', [pos(1) pos(2) pos(1)+30 pos(2)+14]);
end

function addOut(sys, name, port, pos)
add_block('simulink/Sinks/Out1', [sys '/' name], 'Port', num2str(port), ...
    'Position', [pos(1) pos(2) pos(1)+30 pos(2)+14]);
end

function ln(sys, a, b)
add_line(sys, a, b, 'autorouting', 'on');
end

function ok = tryAdd(lib, path, pos)
ok = true;
try
    add_block(lib, path, 'Position', [pos(1) pos(2) pos(1)+80 pos(2)+40]);
catch
    ok = false;
    warning('Khong tim thay block %s (chua cai Simulink Support Package for Arduino?). Dung placeholder.', lib);
end
end

function setCode(blkPath, code)
rt = sfroot;
ch = rt.find('-isa', 'Stateflow.EMChart', 'Path', blkPath);
ch.Script = code;
end

function d = modelsDir()
% Thu muc luu model: <goc repo>/models (neu script nam trong scripts/ thi lay thu muc cha)
here = fileparts(mfilename('fullpath'));
[par, nm] = fileparts(here);
if strcmpi(nm, 'scripts'), root = par; else, root = here; end
d = fullfile(root, 'models');
if ~exist(d, 'dir'), mkdir(d); end
end