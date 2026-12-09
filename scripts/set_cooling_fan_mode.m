function set_cooling_fan_mode(mode)
% Select simulation or live CAN/USB without editing the diagram.
mode = validatestring(mode,{'simulation','live'});
mdl = 'CoolingFanSystem';
load_system(mdl);
if ~strcmp(get_param(mdl,'SimulationStatus'),'stopped')
    error('Stop CoolingFanSystem before switching mode.');
end
live = strcmp(mode,'live');
assignin(get_param(mdl,'ModelWorkspace'),'LiveMode',live);
if live
    set_param(mdl,'StopTime','inf');
else
    set_param(mdl,'StopTime','55');
end
end
