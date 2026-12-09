function build_cooling_fan_arduino_io()
% Build the hardware-only counterpart of CoolingFanSystem for Arduino Connected IO.
% Uno 1 runs uno1_dht_can. Uno 2 runs the Simulink Connected IO server.
mdl = 'CoolingFanSystem_ArduinoIO';
root = fileparts(fileparts(mfilename('fullpath')));
destination = fullfile(root,'models',[mdl '.slx']);
if bdIsLoaded(mdl) || isfile(destination)
    open_system(mdl);
    return
end
new_system(mdl);
set_param(mdl,'HardwareBoard','Arduino Uno','Solver','FixedStepDiscrete', ...
    'FixedStep','0.2','StopTime','inf','ReturnWorkspaceOutputs','on');

block('simulink/Sources/Digital Clock','Time',[30 170 85 200],'SampleTime','0.2');
block('simulink/Discrete/Unit Delay','SPI_PreviousReply',[35 70 115 110], ...
    'SampleTime','0.2','InitialCondition','uint8(zeros(9,1))');
chart('ReceiveCAN',[175 65 315 210], ...
    fileread(fullfile(root,'scripts','mcp2515_connected_io.m')));
block('arduinolib/SPI WriteRead','MCP2515_SPI_D10',[365 45 500 95]);
block('arduinolib/Digital Output','Relay_D7',[900 205 1000 250],'pinNumber','7');
wire('Time/1','ReceiveCAN/2');
wire('SPI_PreviousReply/1','ReceiveCAN/1');
wire('ReceiveCAN/1','MCP2515_SPI_D10/1');
wire('MCP2515_SPI_D10/1','SPI_PreviousReply/1');

chart('FanControl',[550 135 680 250],char(join([
    "function fan = FanControl(temperature, fault)"
    "persistent on"
    "if isempty(on), on = true; end"
    "if fault ~= 0 || ~isfinite(temperature) || temperature >= 30"
    "    on = true;"
    "elseif temperature <= 28"
    "    on = false;"
    "end"
    "fan = on;"
    "end"],newline)));
block('simulink/Logic and Bit Operations/Logical Operator','Relay_ActiveLow', ...
    [735 205 835 250],'Operator','NOT','Inputs','1');
wire('ReceiveCAN/2','FanControl/1');
wire('ReceiveCAN/3','FanControl/2');
wire('FanControl/1','Relay_ActiveLow/1');
wire('Relay_ActiveLow/1','Relay_D7/1');

names = {'Temperature_C','Fault','ReceivedFrames','FanCommand','RelayPinLevel'};
sources = {'ReceiveCAN/2','ReceiveCAN/3','ReceiveCAN/4','FanControl/1','Relay_ActiveLow/1'};
block('simulink/Sinks/Scope','Monitor',[900 50 965 170],'NumInputPorts','5');
for k = 1:numel(names)
    y = 290+50*k;
    block('simulink/Sinks/Display',names{k},[900 y 1005 y+25]);
    block('simulink/Sinks/To Workspace',['Log_' names{k}],[1045 y 1165 y+25], ...
        'VariableName',names{k},'SaveFormat','Timeseries');
    wire(sources{k},[names{k} '/1']);
    wire(sources{k},['Log_' names{k} '/1']);
    wire(sources{k},sprintf('Monitor/%d',k));
end
block('simulink/Sinks/To Workspace','Log_SPI_Command',[570 35 690 65], ...
    'VariableName','SPI_Command','SaveFormat','Timeseries');
block('simulink/Sinks/To Workspace','Log_SPI_Reply',[570 75 690 105], ...
    'VariableName','SPI_Reply','SaveFormat','Timeseries');
wire('ReceiveCAN/1','Log_SPI_Command/1');
wire('MCP2515_SPI_D10/1','Log_SPI_Reply/1');
set_param(mdl,'SimulationCommand','update');
save_system(mdl,destination);
open_system(mdl);

    function block(library,name,position,varargin)
        add_block(library,[mdl '/' name],'Position',position,varargin{:});
    end
    function chart(name,position,code)
        block('simulink/User-Defined Functions/MATLAB Function',name,position);
        rt = sfroot;
        f = rt.find('-isa','Stateflow.EMChart','Path',[mdl '/' name]);
        f.Script = code;
    end
    function wire(source,target)
        add_line(mdl,source,target,'autorouting','on');
    end
end
