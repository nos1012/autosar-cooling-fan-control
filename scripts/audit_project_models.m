function audit = audit_project_models(modelNames)
% AUDIT_PROJECT_MODELS List model blocks and MATLAB Function blocks.
% setup_project; audit = audit_project_models({'CoolingFanControl_SWC','CAN_Relay_Demo'});
% This inventories models actually present; it does not claim instructor approval.
if nargin < 1
    modelNames = {'CoolingFanControl_SWC','CAN_Relay_Demo'};
end
if ischar(modelNames) || isstring(modelNames), modelNames = cellstr(modelNames); end
audit = struct('model',{},'blockCount',{},'blockTypes',{}, ...
    'arduinoBlocks',{},'functionBlocks',{},'unavailable',{});
for k = 1:numel(modelNames)
    mdl = char(modelNames{k});
    a = struct('model',mdl,'blockCount',0,'blockTypes',{{}}, ...
        'arduinoBlocks',{{}},'functionBlocks',{{}},'unavailable','');
    try
        load_system(mdl);
        blocks = find_system(mdl,'FollowLinks','on','LookUnderMasks','all','Type','Block');
        types = get_param(blocks,'BlockType');
        if ischar(types), types = {types}; end
        a.blockCount = numel(blocks);
        a.blockTypes = unique(types);
        for j = 1:numel(blocks)
            ref = get_param(blocks{j},'ReferenceBlock');
            if startsWith(lower(ref),'arduinolib/')
                a.arduinoBlocks{end+1,1} = blocks{j}; %#ok<AGROW>
            end
        end
        rt = sfroot;
        charts = rt.find('-isa','Stateflow.EMChart');
        for j = 1:numel(charts)
            p = charts(j).Path;
            if startsWith(p,[mdl '/'])
                a.functionBlocks{end+1,1} = p; %#ok<AGROW>
            end
        end
        fprintf('\n=== %s ===\n',mdl);
        fprintf('So block: %d; so BlockType khac nhau: %d\n',a.blockCount,numel(a.blockTypes));
        fprintf('BlockType: %s\n',strjoin(a.blockTypes,', '));
        fprintf('Block tham chieu arduinolib: %d\n',numel(a.arduinoBlocks));
        for j=1:numel(a.arduinoBlocks), fprintf('  %s\n',a.arduinoBlocks{j}); end
        fprintf('MATLAB Function: %d\n',numel(a.functionBlocks));
        for j=1:numel(a.functionBlocks), fprintf('  %s\n',a.functionBlocks{j}); end
    catch ME
        a.unavailable = ME.message;
        fprintf('\n%s: khong kiem tra duoc: %s\n',mdl,ME.message);
    end
    audit(end+1) = a; %#ok<AGROW>
end
fprintf(['\nLuu y: BlockType la so lieu tham khao, co the gom SubSystem/Inport/Outport. ' ...
    'Can doi chieu block thu vien thuc su duoc su dung va quy dinh cua giang vien.\n']);
end
