function build_cooling_fan_system()
% Build the shared simulation and physical CAN/USB controller model.
mdl = 'CoolingFanSystem';
root = fileparts(fileparts(mfilename('fullpath')));
destination = fullfile(root,'models',[mdl '.slx']);
if bdIsLoaded(mdl) || isfile(destination)
    open_system(mdl);
    return
end
new_system(mdl);
workspace = get_param(mdl,'ModelWorkspace');
assignin(workspace,'LiveMode',false);
set_param(mdl,'Solver','FixedStepDiscrete','FixedStep','0.2', ...
    'StopTime','55','ReturnWorkspaceOutputs','on');
add_block('simulink/Sources/Constant',[mdl '/Live_Mode'], ...
    'Value','LiveMode','SampleTime','0.2','Position',[230 165 300 195]);
add_block('simulink/User-Defined Functions/MATLAB System',[mdl '/UNO2_CAN_USB'], ...
    'System','CanRelaySerial','SimulateUsing','Interpreted execution', ...
    'Enabled','LiveMode','Position',[40 30 155 120]);

step('Heat',10,24,32,[25 235 80 265]);
step('Cool',26,0,-5,[25 285 80 315]);
add_block('simulink/Math Operations/Sum',[mdl '/Sim_Temperature'], ...
    'Position',[115 243 140 305]);
wire('Heat/1','Sim_Temperature/1');
wire('Cool/1','Sim_Temperature/2');
step('Sensor_Fault_On',34,0,2,[25 365 80 395]);
step('Sensor_Fault_Off',38,0,-2,[25 415 80 445]);
add_block('simulink/Math Operations/Sum',[mdl '/Sim_Sensor_Fault'], ...
    'Position',[115 373 140 435]);
wire('Sensor_Fault_On/1','Sim_Sensor_Fault/1');
wire('Sensor_Fault_Off/1','Sim_Sensor_Fault/2');
step('Stop_CAN_Frames',40,0,1,[25 490 80 520]);
add_block('simulink/Discrete/Delay',[mdl '/CAN_Watchdog_7s'], ...
    'DelayLength','35','Position',[115 485 195 525]);
wire('Stop_CAN_Frames/1','CAN_Watchdog_7s/1');
add_block('simulink/Math Operations/MinMax',[mdl '/Sim_Diagnostic'], ...
    'Function','max','Inputs','2','Position',[220 395 275 460]);
wire('Sim_Sensor_Fault/1','Sim_Diagnostic/1');
wire('CAN_Watchdog_7s/1','Sim_Diagnostic/2');

selector('Temperature_Source','UNO2_CAN_USB/1','Sim_Temperature/1',75);
selector('Fault_Source','UNO2_CAN_USB/2','Sim_Diagnostic/1',250);
chart('ValidateTemperature',[465 130 625 240],join([
    "function [temperature, fault] = ValidateTemperature(raw, sourceFault)"
    "temperature = raw;"
    "fault = sourceFault;"
    "if fault == 0 && (~isfinite(raw) || raw < 0 || raw > 50)"
    "    fault = 2;"
    "end"
    "end"],newline));
chart('FanControl',[680 145 805 225],join([
    "function fan = FanControl(temperature, fault)"
    "persistent fanOn"
    "if isempty(fanOn), fanOn = true; end"
    "if fault ~= 0 || temperature >= 30"
    "    fanOn = true;"
    "elseif temperature <= 28"
    "    fanOn = false;"
    "end"
    "fan = fanOn;"
    "end"],newline));
wire('Temperature_Source/1','ValidateTemperature/1');
wire('Fault_Source/1','ValidateTemperature/2');
wire('ValidateTemperature/1','FanControl/1');
wire('ValidateTemperature/2','FanControl/2');
add_block('simulink/Discrete/Unit Delay',[mdl '/Next_USB_Command'], ...
    'SampleTime','0.2','InitialCondition','true','Position',[620 35 750 70]);
wire('FanControl/1','Next_USB_Command/1');
wire('Next_USB_Command/1','UNO2_CAN_USB/1');

names = {'Temperature_C','Fault','FanCommand','RelayReported'};
sources = {'ValidateTemperature/1','ValidateTemperature/2','FanControl/1','UNO2_CAN_USB/3'};
add_block('simulink/Sinks/Scope',[mdl '/Monitor'], ...
    'NumInputPorts','4','Position',[905 25 965 100]);
for k = 1:numel(names)
    y = 135 + 85*k;
    add_block('simulink/Sinks/Display',[mdl '/' names{k}], ...
        'Position',[920 y 1015 y+28]);
    add_block('simulink/Sinks/To Workspace',[mdl '/Log_' names{k}], ...
        'VariableName',names{k},'SaveFormat','Timeseries', ...
        'Position',[1060 y 1185 y+28]);
    wire(sources{k},[names{k} '/1']);
    wire(sources{k},['Log_' names{k} '/1']);
    wire(sources{k},sprintf('Monitor/%d',k));
end
save_system(mdl,destination);
open_system(mdl);

    function step(name, time, before, after, position)
        add_block('simulink/Sources/Step',[mdl '/' name], ...
            'Time',num2str(time),'Before',num2str(before),'After',num2str(after), ...
            'SampleTime','0.2','Position',position);
    end
    function selector(name, live, simulated, y)
        add_block('simulink/Signal Routing/Switch',[mdl '/' name], ...
            'Criteria','u2 ~= 0','Position',[335 y 385 y+70]);
        wire(live,[name '/1']);
        wire('Live_Mode/1',[name '/2']);
        wire(simulated,[name '/3']);
    end
    function chart(name, position, code)
        add_block('simulink/User-Defined Functions/MATLAB Function',[mdl '/' name], ...
            'Position',position);
        rt = sfroot;
        block = rt.find('-isa','Stateflow.EMChart','Path',[mdl '/' name]);
        block.Script = char(code);
    end
    function wire(source, target)
        add_line(mdl,source,target,'autorouting','on');
    end
end
