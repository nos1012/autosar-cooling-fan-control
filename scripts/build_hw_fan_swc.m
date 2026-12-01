function build_hw_fan_swc()
% BUILD_HW_FAN_SWC  Model chay tren Arduino Uno, DUNG CHUNG cac khoi SWC cua CoolingFanControl_SWC
%
%   Cac khoi duoc COPY tu model mo phong (cung code MATLAB Function):
%     TemperatureSensor_SWC, PackTemp, CanRx, FanController_SWC, FanActuator_SWC
%
%   Phan cung (Uno):
%     A0   : LM35 (Vout)  hoac bien tro 10k (che do demo)          -> xem SENSOR_SRC
%     D2   : nut nhan gia lap MAT CAN (nut noi 5V, 10k keo xuong GND; nhan = mat CAN)
%     D9   : PWM quat (LED + 220 ohm khi thu; MOSFET + quat khi that)
%     D13  : LED bao loi (fault > 0)
%
%   Bien workspace (dat TRUOC khi Build, gia tri duoc nap vao board):
%     SENSOR_SRC = 0 : LM35 that  (T = ADC * 500/1023)
%     SENSOR_SRC = 1 : bien tro demo (xoay het vong ~ 20..120 C)   [mac dinh]
%
%   Chay:  build_model_swc (neu chua co model nguon) ; clear a ; build_hw_fan_swc

src = 'CoolingFanControl_SWC';
if ~bdIsLoaded(src)
    if exist([src '.slx'], 'file'), load_system(src);
    else, error('Khong thay model nguon %s. Chay build_model_swc truoc.', src); end
end

mdl = 'HW_FanController_SWC';
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl); open_system(mdl);
assignin('base', 'SENSOR_SRC', 1);
try, set_param(mdl, 'HardwareBoard', 'Arduino Uno'); catch ME
    warning('Khong dat duoc HardwareBoard: %s', ME.message); end
set_param(mdl, 'Solver', 'FixedStepDiscrete', 'FixedStep', '0.1', 'StopTime', 'inf');

% ---- Copy khoi SWC tu model mo phong ----
cp(src, 'ECU1_Engine/TemperatureSensor_SWC', mdl, 'TemperatureSensor_SWC', [620 40 760 100]);
cp(src, 'CAN/PackTemp',                      mdl, 'PackTemp',             [820 40 910 100]);
cp(src, 'CAN/CanRx',                         mdl, 'CanRx',                [970 60 1060 140]);
cp(src, 'ECU2_FanController/FanController_SWC', mdl, 'FanController_SWC', [1120 60 1260 150]);
cp(src, 'ECU2_FanController/FanActuator_SWC',   mdl, 'FanActuator_SWC',   [1320 60 1440 110]);

% ---- Dau vao nhiet do: A0 ----
ard(mdl, 'arduinolib/Analog Input', 'AI_A0', [30 40 120 80], '0');
add(mdl, 'simulink/Signal Attributes/Data Type Conversion', 'ToDouble', [150 40 210 70], 'OutDataTypeStr', 'double');
% Che do demo bien tro: 0..1023 -> 41..245 counts (~ 20..120 C)
add(mdl, 'simulink/Math Operations/Gain', 'Pot_Gain', [250 20 310 50], 'Gain', '(245-41)/1023');
add(mdl, 'simulink/Math Operations/Bias', 'Pot_Offset', [340 20 400 50], 'Bias', '41');
add(mdl, 'simulink/Sources/Constant', 'SENSOR_SRC', [450 110 530 140], 'Value', 'SENSOR_SRC');
add(mdl, 'simulink/Signal Routing/Switch', 'Src_Select', [480 30 530 90], 'Criteria', 'u2 ~= 0');

% ---- Nut D2 = mat CAN ----
ard(mdl, 'arduinolib/Digital Input', 'DI_D2', [30 200 120 240], '2');
add(mdl, 'simulink/Signal Attributes/Data Type Conversion', 'ToBool', [150 200 210 230], 'OutDataTypeStr', 'boolean');
add(mdl, 'simulink/Logic and Bit Operations/Logical Operator', 'Not_Loss', [250 200 300 230], 'Operator', 'NOT');

% ---- Dau ra: PWM D9 va LED loi D13 ----
add(mdl, 'simulink/Math Operations/Gain', 'To8bit', [1500 60 1560 90], 'Gain', '2.55');
add(mdl, 'simulink/Signal Attributes/Data Type Conversion', 'ToUint8', [1590 60 1650 90], 'OutDataTypeStr', 'uint8');
ard(mdl, 'arduinolib/PWM', 'PWM_D9', [1680 55 1770 95], '9');
add(mdl, 'simulink/Logic and Bit Operations/Compare To Constant', 'Fault_gt0', [1320 200 1390 230], 'relop', '>', 'const', '0');
ard(mdl, 'arduinolib/Digital Output', 'DO_D13', [1430 195 1520 235], '13');

% ---- Noi day ----
ln(mdl, 'AI_A0/1', 'ToDouble/1');
ln(mdl, 'ToDouble/1', 'Pot_Gain/1');
ln(mdl, 'Pot_Gain/1', 'Pot_Offset/1');
ln(mdl, 'Pot_Offset/1', 'Src_Select/1');      % SENSOR_SRC ~= 0 -> bien tro demo
ln(mdl, 'SENSOR_SRC/1', 'Src_Select/2');
ln(mdl, 'ToDouble/1', 'Src_Select/3');        % LM35: counts truc tiep
ln(mdl, 'Src_Select/1', 'TemperatureSensor_SWC/1');
ln(mdl, 'TemperatureSensor_SWC/1', 'PackTemp/1');   % T_filt
ln(mdl, 'TemperatureSensor_SWC/2', 'PackTemp/2');   % sensor_valid
ln(mdl, 'PackTemp/1', 'CanRx/1');
ln(mdl, 'DI_D2/1', 'ToBool/1');
ln(mdl, 'ToBool/1', 'Not_Loss/1');
ln(mdl, 'Not_Loss/1', 'CanRx/2');
ln(mdl, 'CanRx/1', 'FanController_SWC/1');
ln(mdl, 'CanRx/2', 'FanController_SWC/2');
ln(mdl, 'CanRx/3', 'FanController_SWC/3');
ln(mdl, 'FanController_SWC/1', 'FanActuator_SWC/1');
ln(mdl, 'FanActuator_SWC/1', 'To8bit/1');
ln(mdl, 'To8bit/1', 'ToUint8/1');
ln(mdl, 'ToUint8/1', 'PWM_D9/1');
ln(mdl, 'FanController_SWC/2', 'Fault_gt0/1');
ln(mdl, 'Fault_gt0/1', 'DO_D13/1');

save_system(mdl, fullfile(modelsDir(), mdl));
fprintf('\nDa tao model %s (SENSOR_SRC = %d).\n', mdl, evalin('base', 'SENSOR_SRC'));
fprintf('1) Kiem tra chan trong AI_A0 (A0), DI_D2 (2), PWM_D9 (9), DO_D13 (13).\n');
fprintf('2) Dat SENSOR_SRC = 0 neu dung LM35 that.\n');
fprintf('3) clear a ; tab Hardware -> Build, Deploy & Start.\n');
end

% ===================== helper ========================================
function cp(srcMdl, srcPath, dstMdl, name, pos)
add_block([srcMdl '/' srcPath], [dstMdl '/' name], 'Position', pos);
end

function add(sys, lib, name, pos, varargin)
add_block(lib, [sys '/' name], 'Position', pos, varargin{:});
end

function ard(sys, lib, name, pos, pin)
p = [sys '/' name];
add_block(lib, p, 'Position', pos);   % loi neu chua cai support package
fprintf('--- Tham so %s ---\n', name); disp(fieldnames(get_param(p, 'DialogParameters')));
setPin(p, pin);
try, set_param(p, 'SampleTime', '0.1'); catch, end
end

function ln(sys, a, b)
add_line(sys, a, b, 'autorouting', 'on');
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
