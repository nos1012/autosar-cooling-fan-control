function R = evaluate(out, mdl)
% EVALUATE  Danh gia dap ung va on dinh cua model CoolingFanControl
%   R = evaluate()      % tu chay sim roi danh gia
%   R = evaluate(out)   % dung ket qua sim co san (out = sim('CoolingFanControl'))
%
% Chi so: nhiet do dinh, thoi gian qua nhiet, overshoot, settling time,
% so lan dao chieu PWM (chattering), thoi gian phat hien mat CAN, PASS/FAIL.

if nargin < 2, mdl = 'CoolingFanControl_SWC'; end   % hoac 'CoolingFanControl' (ban co so)
T_OVER = 105;   % [C] nguong qua nhiet
TOL    = 3;     % [C] dai sai so cho settling time (bang be rong hysteresis)
CHAT_MAX = 6;   % so lan dao chieu PWM toi da / phut (mot duong ramp = 1 lan, khong dem tung buoc)

if nargin < 1, out = sim(mdl); end

% Thoi diem su kien (doc tu model, neu khong co thi dung mac dinh)
tLoad = 40; tLoss = 120;
try, tLoad = str2double(get_param([mdl '/ECU1_Engine/Load'], 'Time'));
catch
    try, tLoad = str2double(get_param([mdl '/Engine/Load'], 'Time')); catch, end
end
if isnan(tLoad), tLoad = 40; end
try, tLoss = str2double(get_param([mdl '/CAN/CAN_Loss'], 'Time')); catch, end
if isnan(tLoss)   % Time la ten bien workspace (FI_CAN_T)
    try, tLoss = evalin('base', 'FI_CAN_T'); catch, tLoss = 120; end
end
tEnd = out.tout(end);

% Tin hieu (moi tin hieu co vector thoi gian rieng)
tT = out.log_T_meas.Time(:);   T   = out.log_T_meas.Data(:);
tP = out.log_PWM_cmd.Time(:);  pwm = out.log_PWM_cmd.Data(:);
tF = out.log_fault.Time(:);    flt = out.log_fault.Data(:);

R = struct();

%% 1) Toan cuc
[R.T_peak, i] = max(T);  R.T_peak_time = tT(i);
dt = diff(tT);
R.time_over_s = sum(dt(T(1:end-1) > T_OVER));

%% 2) Hai pha truoc khi mat CAN
phases = {'P1_truoc_tai', 0, tLoad; 'P2_sau_tai', tLoad, tLoss};
for k = 1:size(phases, 1)
    name = phases{k,1}; a = phases{k,2}; b = phases{k,3};
    [ts, Tfin, Tpk, Tsd] = settle(tT, T, a, b, TOL);
    R.(name).T_final_C      = Tfin;
    R.(name).T_std_C        = Tsd;
    R.(name).overshoot_C    = max(0, Tpk - Tfin);
    R.(name).settling_s     = ts;
    n = reversals(pwm(tP >= a & tP < b));
    R.(name).pwm_changes    = n;
    R.(name).pwm_changes_per_min = n / ((b - a) / 60);
    R.(name).pwm_final_pct  = mean(pwm(tP >= b-10 & tP < b));
end

%% 3) Mat CAN
iDet = find(tF >= tLoss & flt == 1, 1, 'first');
if isempty(iDet)
    R.can_detect_delay_s = NaN;
else
    R.can_detect_delay_s = tF(iDet) - tLoss;
end
iFull = find(tP >= tLoss & pwm >= 100, 1, 'first');
if isempty(iFull), R.pwm100_delay_s = NaN; else, R.pwm100_delay_s = tP(iFull) - tLoss; end
R.T_end_C   = mean(T(tT >= tEnd-5));
R.T_peak_after_loss = max(T(tT >= tLoss));

%% 4) Ket luan
chk = [ R.T_peak < T_OVER, ...
        R.time_over_s == 0, ...
        ~isnan(R.can_detect_delay_s) && R.can_detect_delay_s <= 0.5, ...
        R.P2_sau_tai.pwm_changes_per_min <= CHAT_MAX, ...
        R.T_peak_after_loss < T_OVER ];
labels = {'Nhiet do dinh < nguong', 'Khong qua nhiet', ...
          'Phat hien mat CAN <= 0.5 s', 'Khong chattering PWM (pha 2)', ...
          'Khong qua nhiet sau khi mat CAN'};
R.checks = cell2struct(num2cell(chk(:)), matlab.lang.makeValidName(labels(:)), 1);
R.PASS = all(chk);

%% In bao cao
fprintf('\n===== DANH GIA CoolingFanControl =====\n');
fprintf('T dinh: %.1f C tai t = %.1f s | thoi gian > %d C: %.2f s\n', ...
    R.T_peak, R.T_peak_time, T_OVER, R.time_over_s);
for k = 1:size(phases, 1)
    p = R.(phases{k,1});
    fprintf('%-12s: T on dinh %.1f C (std %.2f) | overshoot %.1f C | settling %s s | dao chieu PWM %d (%.1f/phut) | PWM cuoi %.0f%%\n', ...
        phases{k,1}, p.T_final_C, p.T_std_C, p.overshoot_C, num2str(p.settling_s, '%.1f'), ...
        p.pwm_changes, p.pwm_changes_per_min, p.pwm_final_pct);
end
fprintf('Mat CAN t=%g s: phat hien sau %.2f s | PWM 100%% sau %.2f s | T dinh sau mat CAN %.1f C | T cuoi %.1f C\n', ...
    tLoss, R.can_detect_delay_s, R.pwm100_delay_s, R.T_peak_after_loss, R.T_end_C);
fprintf('--- Kiem tra ---\n');
for k = 1:numel(chk)
    fprintf('[%s] %s\n', ternary(chk(k), 'PASS', 'FAIL'), labels{k});
end
fprintf('KET LUAN: %s\n\n', ternary(R.PASS, 'DAT', 'CHUA DAT'));

%% Do thi
figure('Name', 'Danh gia CoolingFanControl');
subplot(3,1,1); plot(tT, T); hold on; yline(T_OVER, 'r--', 'Nguong');
xline(tLoad, ':'); xline(tLoss, ':'); ylabel('T (C)'); grid on
subplot(3,1,2); stairs(tP, pwm); xline(tLoad, ':'); xline(tLoss, ':');
ylabel('PWM (%)'); grid on
subplot(3,1,3); stairs(tF, flt); xline(tLoss, ':'); ylabel('fault'); xlabel('t (s)'); grid on
end

% ---------------------------------------------------------------------
function [ts, final, peak, sd] = settle(t, x, t0, t1, tol)
idx = t >= t0 & t < t1;
tt = t(idx); xx = x(idx);
tail = tt >= t1 - 10;
final = mean(xx(tail));
sd    = std(xx(tail));
peak  = max(xx);
last  = find(abs(xx - final) > tol, 1, 'last');
if isempty(last)
    ts = 0;
elseif last == numel(xx)
    ts = NaN;               % chua vao dai sai so trong pha nay
else
    ts = tt(last + 1) - t0;
end
end

function n = reversals(x)
% Dem so lan PWM doi huong (tang <-> giam). Rate Limiter lam PWM giam theo
% tung buoc nho nen khong dem tung buoc.
d = diff(x(:)); d = d(d ~= 0);
n = sum(diff(sign(d)) ~= 0);
end

function s = ternary(c, a, b)
if c, s = a; else, s = b; end
end