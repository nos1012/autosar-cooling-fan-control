function setup_project()
root = fileparts(mfilename('fullpath'));
for d = {'scripts','models','tests','arduino','docs'}
    p = fullfile(root, d{1});
    if ~exist(p, 'dir'), mkdir(p); end
end
addpath(fullfile(root,'scripts'), fullfile(root,'models'));
buildDir = fullfile(root,'build');
if ~exist(buildDir,'dir'), mkdir(buildDir); end
Simulink.fileGenControl('set','CacheFolder',buildDir,'CodeGenFolder',buildDir,'createDir',true);
fprintf('Du an: %s\n', root);
end
