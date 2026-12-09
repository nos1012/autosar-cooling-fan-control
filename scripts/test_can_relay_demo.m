function results = test_can_relay_demo()
% TEST_CAN_RELAY_DEMO Verify simulation behavior, not physical hardware.
% Requires CAN_Relay_Demo to have been generated and be on the MATLAB path.
mdl = 'CAN_Relay_Demo';
load_system(mdl);
out = sim(mdl);
checks = {
    'Nhiet do thap, quat tat', 6, 0, 0;
    'Nhiet do cao, quat bat', 16, 1, 0;
    'Nhiet do giam, quat tat', 36, 0, 0;
    'Mat CAN, quat bat', 52, 1, 1};
name = string(checks(:,1));
time_s = cell2mat(checks(:,2));
fan_actual = zeros(numel(time_s),1);
fault_actual = zeros(numel(time_s),1);
pass = false(numel(time_s),1);
for k=1:numel(time_s)
    fan_actual(k) = sampleAt(out.fan_on,time_s(k));
    fault_actual(k) = sampleAt(out.fault_code,time_s(k));
    pass(k) = fan_actual(k) == checks{k,3} && fault_actual(k) == checks{k,4};
end
% Use SimulationInput so the saved model and the user's current value are untouched.
in = Simulink.SimulationInput(mdl);
in = in.setBlockParameter([mdl '/Sensor_valid'],'Value','0');
bad = sim(in);
name(end+1) = "Loi cam bien, quat bat";
time_s(end+1) = 16;
fan_actual(end+1) = sampleAt(bad.fan_on,16);
fault_actual(end+1) = sampleAt(bad.fault_code,16);
pass(end+1) = fan_actual(end) == 1 && fault_actual(end) == 2;
results = table(name,time_s,fan_actual,fault_actual,pass);
disp(results);
assert(all(pass),'Mot hoac nhieu kiem thu mo phong that bai; xem bang ket qua.');
fprintf('Cac kiem thu nay chi ap dung cho mo phong, khong xac nhan phan cung.\n');
end

function value = sampleAt(signal,t)
index = find(signal.Time <= t,1,'last');
assert(~isempty(index),'Khong co mau tai thoi diem %g.',t);
data = squeeze(signal.Data);
value = double(data(index));
end
