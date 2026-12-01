function build_model_swc()
% BUILD_MODEL_SWC  Model theo cau truc SWC (AUTOSAR-inspired), cam bien LM35, co loc + fault injection
%
%   ECU1_Engine
%     EngineThermal (plant) -> LM35 model -> ADC 10-bit -> [FaultInject] -> (HW_MODE: A0 that)
%     TemperatureSensor_SWC : SensorConv (validate) -> LowPass (filter)  => T_filt, sensor_valid
%   CAN (mo phong)          : PackTemp -> delay -> CanRx (watchdog)      => T_rx, valid, can_ok
%   ECU2_FanController
%     FanController_SWC     : FanControl (hysteresis, fail-safe)         => pwm_req, fault
%     FanActuator_SWC       : rate limit + saturation                    => duty
%   FanPlant                : dong hoc quat (+ PWM D9 khi HW_MODE)
%   Mon                     : Scope + log
%
%   Bien dieu khien (workspace):
%     HW_MODE         0 = LM35 mo phong, 1 = doc LM35 that o A0
%     FI_SENSOR_MODE  0 khong loi | 1 ADC=0 (ho/chap GND) | 2 ADC=1023 (chap 5V) | 3 ket gia tri
%     FI_SENSOR_T     thoi diem gay loi cam bien [s]
%     FI_CAN_T        thoi diem mat CAN [s]
%
%   Chay:  build_model_swc   roi   out = sim('CoolingFanControl_SWC');

mdl = 'CoolingFanControl_SWC';
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl); open_system(mdl);
assignin('base', 'HW_MODE', 0);
assignin('base', 'FI_SENSOR_MODE', 0);
assignin('base', 'FI_SENSOR_T', 150);
assignin('base', 'FI_CAN_T', 120);
set_param(mdl, 'Solver', 'ode1', 'FixedStep', '0.01', 'StopTime', '200');

mk(mdl, 'ECU1_Engine',        [60 80 230 180]);
mk(mdl, 'CAN',                [320 80 480 180]);
mk(mdl, 'ECU2_FanController', [570 80 740 180]);
mk(mdl, 'FanPlant',           [830 80 990 180]);
mk(mdl, 'Mon',                [570 280 740 380]);
add_block('simulink/Discrete/Unit Delay', [mdl '/FanDelay'], ...
    'SampleTime', '0.01', 'InitialCondition', '0', 'Position', [830 230 890 260]);

buildECU1([mdl '/ECU1_Engine']);
buildCAN ([mdl '/CAN']);
buildECU2([mdl '/ECU2_FanController']);
buildPlant([mdl '/FanPlant']);
buildMon ([mdl '/Mon']);

% ---- Noi day top-level ----
ln(mdl, 'ECU1_Engine/1', 'CAN/1');                 % T_filt
ln(mdl, 'ECU1_Engine/2', 'CAN/2');                 % sensor_valid
ln(mdl, 'CAN/1', 'ECU2_FanController/1');          % T_rx
ln(mdl, 'CAN/2', 'ECU2_FanController/2');          % valid
ln(mdl, 'CAN/3', 'ECU2_FanController/3');          % can_ok
ln(mdl, 'ECU2_FanController/1', 'FanPlant/1');     % duty
ln(mdl, 'FanPlant/1', 'FanDelay/1');
ln(mdl, 'FanDelay/1', 'ECU1_Engine/1');            % vong kin
ln(mdl, 'ECU1_Engine/3', 'Mon/1');                 % T_true
ln(mdl, 'ECU1_Engine/1', 'Mon/2');                 % T_meas (da loc)
ln(mdl, 'ECU2_FanController/1', 'Mon/3');          % PWM_cmd
ln(mdl, 'FanPlant/1', 'Mon/4');                    % Fan_Speed
ln(mdl, 'ECU2_FanController/2', 'Mon/5');          % fault

try, Simulink.BlockDiagram.arrangeSystem(mdl); catch, end
save_system(mdl, fullfile(modelsDir(), mdl));
fprintf('Da tao model %s. Chay: out = sim(''%s''); R = evaluate(out);\n', mdl, mdl);
end

% =====================================================================
function buildECU1(s)
addIn(s, 'Fan_Speed_fb', 1, [20 40]);
addOut(s, 'T_filt', 1, [1100 60]);
addOut(s, 'sensor_valid', 2, [1100 100]);
addOut(s, 'T_true', 3, [400 20]);

% --- Dong co (nhiet) ---
add(s, 'simulink/Sources/Constant', 'Tbase', [20 100], 'Value', '110');
add(s, 'simulink/Sources/Step', 'Load', [20 160], 'Time', '40', 'Before', '0', 'After', '8');
add(s, 'simulink/Math Operations/Gain', 'Kfan', [100 40], 'Gain', '40');
add(s, 'simulink/Math Operations/Sum', 'Sum_Tss', [200 100], 'Inputs', '++-');
add(s, 'simulink/Math Operations/Sum', 'Sum_Err', [300 100], 'Inputs', '+-');
add(s, 'simulink/Math Operations/Gain', 'InvTau', [380 100], 'Gain', '1/30');
add(s, 'simulink/Continuous/Integrator', 'Thermal', [460 100], 'InitialCondition', '85');

% --- LM35 + ADC 10 bit (Vref = 5 V): counts = T * 0.01 V/C / 5 V * 1023 ---
add(s, 'simulink/Math Operations/Gain', 'LM35_Gain', [540 100], 'Gain', '1023/500');
add(s, 'simulink/Sources/Band-Limited White Noise', 'LM35_Noise', [540 180], 'Cov', '0.036', 'Ts', '0.1');
add(s, 'simulink/Math Operations/Sum', 'Sum_Noise', [630 110], 'Inputs', '++');
add(s, 'simulink/Discontinuities/Saturation', 'Sat_ADC', [710 110], 'UpperLimit', '1023', 'LowerLimit', '0');
add(s, 'simulink/Discrete/Zero-Order Hold', 'ADC_Sample', [790 110], 'SampleTime', '0.1');
add(s, 'simulink/Math Operations/Rounding Function', 'ADC_Round', [870 110], 'Operator', 'round');

% --- Fault injection (chi o nhanh mo phong) ---
add(s, 'simulink/Sources/Constant', 'FI_Mode', [790 200], 'Value', 'FI_SENSOR_MODE');
add(s, 'simulink/Sources/Constant', 'FI_Time', [790 250], 'Value', 'FI_SENSOR_T');
add(s, 'simulink/Sources/Clock', 'Sim_Time', [700 300]);
add(s, 'simulink/Discrete/Zero-Order Hold', 'Time_Sample', [790 300], 'SampleTime', '0.1');
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'FaultInject', [950 110 1030 200]);

% --- Nhanh phan cung: LM35 that o A0 ---
ardOrConst(s, 'arduinolib/Analog Input', 'AI_A0', [540 380], '0');
add(s, 'simulink/Signal Attributes/Data Type Conversion', 'ToDouble', [660 380], 'OutDataTypeStr', 'double');
add(s, 'simulink/Sources/Constant', 'HW_Sel', [900 380], 'Value', 'HW_MODE');
add(s, 'simulink/Signal Routing/Switch', 'Src_Select', [1000 360], 'Criteria', 'u2 ~= 0');

% --- TemperatureSensor_SWC ---
mkSub(s, 'TemperatureSensor_SWC', [1050 360 1170 420]);
tag([s '/TemperatureSensor_SWC'], 'Runnable: Run_TempSensor\nTs = 100 ms');
buildTempSWC([s '/TemperatureSensor_SWC']);

setCode([s '/FaultInject'], [ ...
'function adc_out = FaultInject(adc, mode, t_inj, t)' newline ...
'% mode: 0 khong loi | 1 ADC=0 | 2 ADC=1023 | 3 ket gia tri truoc khi loi' newline ...
'persistent held' newline ...
'if isempty(held), held = adc; end' newline ...
'adc_out = adc;' newline ...
'if t >= t_inj' newline ...
'    if mode == 1' newline ...
'        adc_out = 0;' newline ...
'    elseif mode == 2' newline ...
'        adc_out = 1023;' newline ...
'    elseif mode == 3' newline ...
'        adc_out = held;' newline ...
'    end' newline ...
'else' newline ...
'    held = adc;' newline ...
'end' newline ...
'end' newline]);

ln(s, 'Fan_Speed_fb/1', 'Kfan/1');
ln(s, 'Tbase/1', 'Sum_Tss/1');
ln(s, 'Load/1', 'Sum_Tss/2');
ln(s, 'Kfan/1', 'Sum_Tss/3');
ln(s, 'Sum_Tss/1', 'Sum_Err/1');
ln(s, 'Thermal/1', 'Sum_Err/2');
ln(s, 'Sum_Err/1', 'InvTau/1');
ln(s, 'InvTau/1', 'Thermal/1');
ln(s, 'Thermal/1', 'T_true/1');
ln(s, 'Thermal/1', 'LM35_Gain/1');
ln(s, 'LM35_Gain/1', 'Sum_Noise/1');
ln(s, 'LM35_Noise/1', 'Sum_Noise/2');
ln(s, 'Sum_Noise/1', 'Sat_ADC/1');
ln(s, 'Sat_ADC/1', 'ADC_Sample/1');
ln(s, 'ADC_Sample/1', 'ADC_Round/1');
ln(s, 'ADC_Round/1', 'FaultInject/1');
ln(s, 'FI_Mode/1', 'FaultInject/2');
ln(s, 'FI_Time/1', 'FaultInject/3');
ln(s, 'Sim_Time/1', 'Time_Sample/1');
ln(s, 'Time_Sample/1', 'FaultInject/4');
ln(s, 'AI_A0/1', 'ToDouble/1');
ln(s, 'ToDouble/1', 'Src_Select/1');     % HW
ln(s, 'HW_Sel/1', 'Src_Select/2');
ln(s, 'FaultInject/1', 'Src_Select/3');  % SIM
ln(s, 'Src_Select/1', 'TemperatureSensor_SWC/1');
ln(s, 'TemperatureSensor_SWC/1', 'T_filt/1');
ln(s, 'TemperatureSensor_SWC/2', 'sensor_valid/1');
end

function buildTempSWC(s)
addIn(s, 'adc_counts', 1, [20 40]);
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'SensorConv', [120 30 220 90]);
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'LowPass', [280 30 360 80]);
addOut(s, 'T_filt', 1, [440 40]);
addOut(s, 'sensor_valid', 2, [440 100]);

setCode([s '/SensorConv'], [ ...
'function [T_raw, valid] = SensorConv(adc)' newline ...
'% LM35: 10 mV/C; ADC 10 bit, Vref 5 V  ->  T = adc*500/1023' newline ...
'% Hop le: adc trong (2, 320) ~ 1..156 C; ngoai dai = ho mach / chap.' newline ...
'% Chan doan ket cam bien: 100 mau 100 ms giong het nhau (10 s) = khong hop le.' newline ...
'% Nguong nay la gia tri demo; can hieu chinh theo do nhieu cua phan cung that.' newline ...
'persistent last last_adc same_count' newline ...
'if isempty(last)' newline ...
'    last = 25; last_adc = adc; same_count = uint16(0);' newline ...
'end' newline ...
'in_range = (adc > 2) && (adc < 320);' newline ...
'if in_range' newline ...
'    if adc == last_adc' newline ...
'        if same_count < 60000, same_count = same_count + 1; end' newline ...
'    else' newline ...
'        same_count = uint16(0);' newline ...
'    end' newline ...
'    last_adc = adc;' newline ...
'end' newline ...
'valid = in_range && (same_count < 100);' newline ...
'if valid, last = adc * 500 / 1023; end   % loi: giu gia tri hop le cuoi' newline ...
'T_raw = last;' newline ...
'end' newline]);

setCode([s '/LowPass'], [ ...
'function y = LowPass(x)' newline ...
'% Loc thong thap bac 1: y += 0.2*(x-y)   (Ts = 100 ms)' newline ...
'persistent st' newline ...
'if isempty(st), st = x; end' newline ...
'st = st + 0.2 * (x - st);' newline ...
'y = st;' newline ...
'end' newline]);

ln(s, 'adc_counts/1', 'SensorConv/1');
ln(s, 'SensorConv/1', 'LowPass/1');
ln(s, 'LowPass/1', 'T_filt/1');
ln(s, 'SensorConv/2', 'sensor_valid/1');
end

% =====================================================================
function buildCAN(s)
addIn(s, 'T_filt', 1, [20 40]);
addIn(s, 'sensor_valid', 2, [20 80]);
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'PackTemp', [140 40 230 100]);
add(s, 'simulink/Discrete/Unit Delay', 'Bus_Delay', [300 50], 'SampleTime', '0.1', 'InitialCondition', 'zeros(8,1)');
add(s, 'simulink/Sources/Step', 'CAN_Loss', [20 200], 'Time', 'FI_CAN_T', 'Before', '0', 'After', '1');
add(s, 'simulink/Logic and Bit Operations/Logical Operator', 'Not_Loss', [110 200], 'Operator', 'NOT');
add(s, 'simulink/Discrete/Zero-Order Hold', 'Ts_Event', [200 200], 'SampleTime', '0.1');
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'CanRx', [420 90 510 170]);
addOut(s, 'T_rx', 1, [600 100]);
addOut(s, 'valid', 2, [600 140]);
addOut(s, 'can_ok', 3, [600 180]);

setCode([s '/PackTemp'], [ ...
'function data = PackTemp(temp, ok)' newline ...
'% Frame CAN ID 0x100, 8 byte: byte1-2 = (T+40)*10 big-endian; 0xFFFF = khong hop le' newline ...
'raw = uint16(max(0, min(65534, round((temp + 40) * 10))));' newline ...
'if ~ok, raw = uint16(65535); end' newline ...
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

ln(s, 'T_filt/1', 'PackTemp/1');
ln(s, 'sensor_valid/1', 'PackTemp/2');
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
function buildECU2(s)
addIn(s, 'T_rx', 1, [20 40]);
addIn(s, 'valid', 2, [20 80]);
addIn(s, 'can_ok', 3, [20 120]);
addOut(s, 'duty', 1, [500 50]);
addOut(s, 'fault', 2, [500 110]);

mkSub(s, 'FanController_SWC', [150 40 290 130]);
tag([s '/FanController_SWC'], 'Runnable: Run_FanController\nTs = 100 ms');
buildCtrlSWC([s '/FanController_SWC']);

mkSub(s, 'FanActuator_SWC', [350 40 470 90]);
tag([s '/FanActuator_SWC'], 'Runnable: Run_FanActuator\nTs = 100 ms');
buildActSWC([s '/FanActuator_SWC']);

ln(s, 'T_rx/1', 'FanController_SWC/1');
ln(s, 'valid/1', 'FanController_SWC/2');
ln(s, 'can_ok/1', 'FanController_SWC/3');
ln(s, 'FanController_SWC/1', 'FanActuator_SWC/1');
ln(s, 'FanActuator_SWC/1', 'duty/1');
ln(s, 'FanController_SWC/2', 'fault/1');
end

function buildCtrlSWC(s)
addIn(s, 'T_rx', 1, [20 40]);
addIn(s, 'valid', 2, [20 80]);
addIn(s, 'can_ok', 3, [20 120]);
add(s, 'simulink/User-Defined Functions/MATLAB Function', 'FanControl', [140 50 230 130]);
add(s, 'simulink/Signal Attributes/Data Type Conversion', 'Fault_dbl', [290 110], 'OutDataTypeStr', 'double');
addOut(s, 'pwm_req', 1, [400 60]);
addOut(s, 'fault', 2, [400 120]);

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
ln(s, 'FanControl/1', 'pwm_req/1');
ln(s, 'FanControl/2', 'Fault_dbl/1');
ln(s, 'Fault_dbl/1', 'fault/1');
end

function buildActSWC(s)
addIn(s, 'pwm_req', 1, [20 40]);
add(s, 'simulink/Discontinuities/Rate Limiter', 'PWM_Slew', [120 30], 'RisingSlewLimit', '1000', 'FallingSlewLimit', '-10');
add(s, 'simulink/Discontinuities/Saturation', 'Sat_PWM', [230 30], 'UpperLimit', '100', 'LowerLimit', '0');
addOut(s, 'duty', 1, [340 40]);
ln(s, 'pwm_req/1', 'PWM_Slew/1');
ln(s, 'PWM_Slew/1', 'Sat_PWM/1');
ln(s, 'Sat_PWM/1', 'duty/1');
end

% =====================================================================
function buildPlant(s)
addIn(s, 'duty', 1, [20 60]);
add(s, 'simulink/Math Operations/Gain', 'Duty', [120 40], 'Gain', '0.01');
add(s, 'simulink/Continuous/Transfer Fcn', 'FanDynamics', [220 40], 'Numerator', '1', 'Denominator', '[1.5 1]');
addOut(s, 'Fan_Speed', 1, [340 50]);

add(s, 'simulink/Math Operations/Gain', 'To8bit', [120 140], 'Gain', '2.55');
add(s, 'simulink/Signal Attributes/Data Type Conversion', 'ToUint8', [220 140], 'OutDataTypeStr', 'uint8');
ardSink(s, 'arduinolib/PWM', 'PWM_D9', [320 140], '9');

ln(s, 'duty/1', 'Duty/1');
ln(s, 'Duty/1', 'FanDynamics/1');
ln(s, 'FanDynamics/1', 'Fan_Speed/1');
ln(s, 'duty/1', 'To8bit/1');
ln(s, 'To8bit/1', 'ToUint8/1');
ln(s, 'ToUint8/1', 'PWM_D9/1');
end

function buildMon(s)
names = {'T_true', 'T_meas', 'PWM_cmd', 'Fan_Speed', 'fault'};
add(s, 'simulink/Sinks/Scope', 'Scope', [300 60 340 200], 'NumInputPorts', '5');
for k = 1:5
    y = 20 + 60*(k-1);
    addIn(s, names{k}, k, [20 y]);
    add(s, 'simulink/Sinks/To Workspace', ['Log_' names{k}], [140 y 220 y+30], ...
        'VariableName', ['log_' names{k}], 'SaveFormat', 'Timeseries');
    ln(s, [names{k} '/1'], ['Log_' names{k} '/1']);
    ln(s, [names{k} '/1'], ['Scope/' num2str(k)]);
end
add(s, 'simulink/Logic and Bit Operations/Compare To Constant', 'OverTemp', [140 340], 'relop', '>', 'const', '105');
add(s, 'simulink/Sinks/To Workspace', 'Log_overtemp', [260 340 340 370], 'VariableName', 'log_overtemp', 'SaveFormat', 'Timeseries');
ln(s, 'T_true/1', 'OverTemp/1');
ln(s, 'OverTemp/1', 'Log_overtemp/1');
end

% ===================== helper ========================================
function mk(sys, name, pos)
add_block('built-in/SubSystem', [sys '/' name], 'Position', pos);
end

function mkSub(sys, name, pos)
add_block('built-in/SubSystem', [sys '/' name], 'Position', pos);
end

function tag(path, txt)
set_param(path, 'AttributesFormatString', sprintf(txt));
end

function add(sys, lib, name, pos, varargin)
if numel(pos) == 2, pos = [pos(1) pos(2) pos(1)+70 pos(2)+30]; end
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

function ardOrConst(sys, lib, name, pos, pin)
p = [sys '/' name];
try
    add_block(lib, p, 'Position', [pos(1) pos(2) pos(1)+90 pos(2)+40]);
    setPin(p, pin);
    try, set_param(p, 'SampleTime', '0.1'); catch, end
catch
    warning('Khong tim thay %s. Dung Constant 0 thay the.', lib);
    add_block('simulink/Sources/Constant', p, 'Value', '0', 'Position', [pos(1) pos(2) pos(1)+60 pos(2)+30]);
end
end

function ardSink(sys, lib, name, pos, pin)
p = [sys '/' name];
try
    add_block(lib, p, 'Position', [pos(1) pos(2) pos(1)+80 pos(2)+40]);
    setPin(p, pin);
catch
    warning('Khong tim thay %s. Dung Terminator thay the.', lib);
    add_block('simulink/Sinks/Terminator', p, 'Position', [pos(1) pos(2) pos(1)+30 pos(2)+30]);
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

function setPin(p, pin)
% Tu tim tham so chan cua block Arduino va thu cac dinh dang gia tri ('A0'/'0', '9'/'D9')
fn = fieldnames(get_param(p, 'DialogParameters'));
k = find(contains(lower(fn), 'pin'), 1);
if isempty(k)
    warning('Block %s: khong thay tham so chan. Cac tham so: %s', p, strjoin(fn', ', '));
    return;
end
ref = '';
try, ref = get_param(p, 'ReferenceBlock'); catch, end
if contains(ref, 'Analog')
    cands = {pin, ['A' pin]};
else
    cands = {pin, ['D' pin]};
end
for i = 1:numel(cands)
    try
        set_param(p, fn{k}, cands{i});
        fprintf('%s: %s = %s\n', p, fn{k}, cands{i});
        return;
    catch
    end
end
warning('Khong dat duoc chan %s cho %s (tham so %s). Dat bang tay.', pin, p, fn{k});
end
