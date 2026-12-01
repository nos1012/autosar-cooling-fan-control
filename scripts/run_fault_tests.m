function Tbl = run_fault_tests()
% RUN_FAULT_TESTS  Chay lien tiep cac kich ban fault-injection tren CoolingFanControl_SWC
%   Tbl = run_fault_tests
%
%   Kich ban:
%     S0  Co ban          : khong loi
%     S1  Mat CAN         : mat frame tu t = 120 s              (ky vong fault = 1)
%     S2  ADC = 0         : cam bien ho/chap GND tu t = 60 s    (ky vong fault = 2)
%     S3  ADC = 1023      : cam bien chap 5V tu t = 60 s        (ky vong fault = 2)
%     S4  Ket gia tri     : cam bien ket gia tri hop le tu 60 s (ky vong fault = 2 sau <= 10.5 s)
%
%   Tu dat lai cac bien FI_* truoc/sau khi chay. Ket qua ghi vao thu muc tests/:
%     fault_test_results.csv, fault_test_results.md, fault_test_overview.png

fprintf('run_fault_tests v4\n');
mdl = 'CoolingFanControl_SWC';
if ~bdIsLoaded(mdl)
    if exist([mdl '.slx'], 'file'), load_system(mdl);
    else, error('Khong tim thay model %s. Chay build_model_swc truoc.', mdl); end
end

% Luu va khoi phuc bien workspace
names = {'FI_SENSOR_MODE', 'FI_SENSOR_T', 'FI_CAN_T', 'HW_MODE'};
saved = cell(size(names));
for i = 1:numel(names)
    try, saved{i} = evalin('base', names{i}); catch, saved{i} = []; end
end
cleaner = onCleanup(@() restoreVars(names, saved));
assignin('base', 'HW_MODE', 0);

NOLOSS = 1e6;   % thoi diem "khong bao gio"
%            ten                 mode  tSens  tCAN    tInj   ky vong ma  co phat hien?
S = { 'S0_co_ban',               0,    150,   NOLOSS, NaN,   0,          false ; ...
      'S1_mat_CAN',              0,    150,   120,    120,   1,          true  ; ...
      'S2_ADC_0_ho_chap_GND',    1,    60,    NOLOSS, 60,    2,          true  ; ...
      'S3_ADC_1023_chap_5V',     2,    60,    NOLOSS, 60,    2,          true  ; ...
      'S4_cam_bien_ket',         3,    60,    NOLOSS, 60,    2,          true  };
nS = size(S, 1);

rows = cell(nS, 1);
fig = figure('Name', 'Fault injection overview', 'Position', [50 50 1400 700]);

for k = 1:nS
    name = S{k,1}; mode = S{k,2}; tSens = S{k,3}; tCan = S{k,4}; tInj = S{k,5};
    expCode = S{k,6}; expDetect = S{k,7};

    assignin('base', 'FI_SENSOR_MODE', mode);
    assignin('base', 'FI_SENSOR_T', tSens);
    assignin('base', 'FI_CAN_T', tCan);
    fprintf('Chay %s ...\n', name);
    out = sim(mdl);

    tT = out.log_T_true.Time(:);   T   = out.log_T_true.Data(:);
    tP = out.log_PWM_cmd.Time(:);  pwm = out.log_PWM_cmd.Data(:);
    tF = out.log_fault.Time(:);    flt = out.log_fault.Data(:);

    dt = diff(tT);
    R = struct();
    R.scenario     = string(name);
    R.T_peak_C     = max(T);
    R.time_over_105_s = sum(dt(T(1:end-1) > 105));
    R.T_end_C      = mean(T(tT >= tT(end) - 5));

    if isnan(tInj)
        iDet = find(flt > 0, 1, 'first');
        R.detect_delay_s = NaN;
        if isempty(iDet), R.fault_code = 0; else, R.fault_code = flt(iDet); end
        R.pwm100_delay_s = NaN;
        R.T_peak_after_C = NaN;
        ok = isempty(iDet) && R.time_over_105_s == 0;
        if ok, R.result = "PASS"; else, R.result = "FAIL"; end
    else
        iDet = find(tF >= tInj & flt > 0, 1, 'first');
        if isempty(iDet)
            R.detect_delay_s = NaN; R.fault_code = 0;
        else
            R.detect_delay_s = tF(iDet) - tInj; R.fault_code = flt(iDet);
        end
        iFull = find(tP >= tInj & pwm >= 100, 1, 'first');
        if isempty(iFull), R.pwm100_delay_s = NaN; else, R.pwm100_delay_s = tP(iFull) - tInj; end
        R.T_peak_after_C = max(T(tT >= tInj));

        detected = ~isempty(iDet);
        if expDetect
            % Ket cam bien dung nguong 100 mau x 100 ms; cac loi khac phai <= 0.5 s.
            if mode == 3, maxDetectDelay = 10.5; else, maxDetectDelay = 0.5; end
            ok = detected && R.fault_code == expCode && R.detect_delay_s <= maxDetectDelay ...
                 && ~isnan(R.pwm100_delay_s) && R.pwm100_delay_s <= maxDetectDelay && R.time_over_105_s == 0;
            if ok, R.result = "PASS"; else, R.result = "FAIL"; end
        else
            if detected, R.result = "DETECTED (ngoai du kien)";
            else,        R.result = "GIOI HAN: chua phat hien"; end
        end
    end
    rows{k} = R;

    % Do thi tong quan
    subplot(3, nS, k);          plot(tT, T); grid on; title(strrep(name, '_', '\_'));
    if k == 1, ylabel('T that (C)'); end
    subplot(3, nS, nS + k);     stairs(tP, pwm); grid on; ylim([-5 110]);
    if k == 1, ylabel('PWM (%)'); end
    subplot(3, nS, 2*nS + k);   stairs(tF, flt); grid on; ylim([-0.2 2.5]);
    if k == 1, ylabel('fault'); end
    xlabel('t (s)');
end

Tbl = struct2table([rows{:}]);

% ---- Ghi ket qua ----
% Ghi vao <goc repo>/tests (neu script nam trong thu muc scripts/ thi lay thu muc cha)
here = fileparts(mfilename('fullpath'));
[par, nm] = fileparts(here);
if strcmpi(nm, 'scripts'), root = par; else, root = here; end
outDir = fullfile(root, 'tests');
if ~exist(outDir, 'dir'), mkdir(outDir); end
writetable(Tbl, fullfile(outDir, 'fault_test_results.csv'));
try, saveas(fig, fullfile(outDir, 'fault_test_overview.png')); catch, end

fid = fopen(fullfile(outDir, 'fault_test_results.md'), 'w');
fprintf(fid, '| Kich ban | T dinh (C) | Qua nhiet > 105C (s) | Tre phat hien (s) | Ma loi | PWM 100%% sau (s) | Ket qua |\n');
fprintf(fid, '|---|---|---|---|---|---|---|\n');
for k = 1:numel(rows)
    r = rows{k};   % ghi tu struct goc (khong qua struct2table de tranh kieu cell)
    fprintf(fid, '| %s | %.1f | %.2f | %s | %d | %s | %s |\n', ...
        char(r.scenario), r.T_peak_C, r.time_over_105_s, ...
        num2s(r.detect_delay_s), r.fault_code, num2s(r.pwm100_delay_s), char(r.result));
end
fclose(fid);

fprintf('\n===== KET QUA FAULT INJECTION =====\n');
disp(Tbl(:, {'scenario', 'T_peak_C', 'time_over_105_s', 'detect_delay_s', 'fault_code', 'pwm100_delay_s', 'result'}));
fprintf('Da ghi: %s\n', outDir);
end

function s = tstr(x)
% Chuyen phan tu bang (string / cell / char) thanh char de fprintf
if iscell(x), x = x{1}; end
s = char(x);
end

function s = num2s(x)
if isnan(x), s = '-'; else, s = sprintf('%.2f', x); end
end

function restoreVars(names, saved)
for i = 1:numel(names)
    if ~isempty(saved{i}), assignin('base', names{i}, saved{i}); end
end
end
