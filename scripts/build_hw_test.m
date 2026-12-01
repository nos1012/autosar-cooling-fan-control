function build_hw_test()
% BUILD_HW_TEST  Model thu phan cung: bien tro A0 -> PWM D9 (LED) tren Arduino Uno
%   Chay:  build_hw_test
%   Sau do trong model: tab Hardware -> "Build, Deploy & Start" (hoac Monitor & Tune)
%   LUU Y: gõ  clear a  truoc khi build de giai phong cong COM.

mdl = 'HW_Test';
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl); open_system(mdl);

% Cau hinh board
try
    set_param(mdl, 'HardwareBoard', 'Arduino Uno');
catch ME
    warning('Khong dat duoc HardwareBoard: %s', ME.message);
end
set_param(mdl, 'Solver', 'FixedStepDiscrete', 'FixedStep', '0.05', 'StopTime', 'inf');

% Khoi
ai  = [mdl '/Analog_Input_A0'];
add_block('arduinolib/Analog Input', ai, 'Position', [40 60 140 100]);
add_block('simulink/Signal Attributes/Data Type Conversion', [mdl '/ToDouble'], ...
    'OutDataTypeStr', 'double', 'Position', [180 60 240 100]);
add_block('simulink/Math Operations/Gain', [mdl '/ADC_to_PWM'], ...
    'Gain', '255/1023', 'Position', [280 60 340 100]);
add_block('simulink/Signal Attributes/Data Type Conversion', [mdl '/ToUint8'], ...
    'OutDataTypeStr', 'uint8', 'Position', [380 60 440 100]);
pw = [mdl '/PWM_D9'];
add_block('arduinolib/PWM', pw, 'Position', [480 60 560 100]);

% Tim ten tham so that cua block (de kiem tra chan A0 / D9)
fprintf('--- Tham so block Analog Input ---\n');  disp(fieldnames(get_param(ai, 'DialogParameters')));
fprintf('--- Tham so block PWM ---\n');           disp(fieldnames(get_param(pw, 'DialogParameters')));
setPin(ai, '0');
try, set_param(ai, 'SampleTime', '0.05'); catch, end
setPin(pw, '9');

add_line(mdl, 'Analog_Input_A0/1', 'ToDouble/1');
add_line(mdl, 'ToDouble/1', 'ADC_to_PWM/1');
add_line(mdl, 'ADC_to_PWM/1', 'ToUint8/1');
add_line(mdl, 'ToUint8/1', 'PWM_D9/1');

save_system(mdl, fullfile(modelsDir(), mdl));
fprintf('\nDa tao model %s. Kiem tra chan A0 va D9 trong 2 block, roi Build, Deploy & Start.\n', mdl);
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
