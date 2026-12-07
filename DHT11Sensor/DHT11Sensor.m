classdef DHT11Sensor < matlab.System ...
        & coder.ExternalDependency & matlabshared.devicedriverbuilder.Utilities

    % DHT11 temperature and humidity
    %#codegen
    %#ok<*EMCA>

    properties

    end

    properties(Access = protected)
        Logo = 'IO Device Builder';
    end

    properties (Nontunable)
        SampleTime = -1;

    end

    properties (Access = private)


    end

    methods
        % Constructor
        function obj = DHT11Sensor(varargin)
            setProperties(obj,nargin,varargin{:});
        end

        function set.SampleTime(obj,newTime)

            validateattributes(newTime,{'numeric'},{'nonempty','nonnan'},'','''Sample time''');
            isOk = isreal(newTime) && ...
                (all(all(isfinite(newTime))) || all(all(isinf(newTime)))) && ... %need to work all dimensions to scalar logical
                isscalar(newTime);

            coder.internal.errorIf(~isOk,'matlab_sensors:general:InvalidSampleTimeNeedScalar');
            if ~isreal(newTime)
                newTime = real(newTime);
            end

            coder.internal.errorIf((newTime(1) < 0.0 && newTime(1) ~= -1.0),'matlab_sensors:general:InvalidSampleTimeNeedPositive');

            if numel(newTime) == 2
                coder.internal.errorIf((newTime(1) > 0.0 && newTime(2) >= newTime(1)),'matlab_sensors:general:InvalidSampleTimeNeedSmallerOffset');
                coder.internal.errorIf((newTime(1) == -1.0 && newTime(2) ~= 0.0),'matlab_sensors:general:InvalidSampleTimeNeedZeroOffset');
                coder.internal.errorIf((newTime(1) == 0.0 && newTime(2) ~= 1.0),'matlab_sensors:general:InvalidSampleTimeNeedOffsetOne');
            end

            obj.SampleTime = newTime;
        end
    end

    methods (Access=protected)
        function setupImpl(obj)
            if coder.target('RtwForRapid')
                % Rapid Accelerator. In this mode, coder.target('Rtw')
                % returns true as well, so it is important to check for
                % 'RtwForRapid' before checking for 'Rtw'

                %pass
            elseif ~coder.target('MATLAB')
                coder.cinclude('DHT11Sensor.h');
                coder.ceval('setupFunctionDHT11Sensor');
            end
        end

        function validateInputsImpl(obj,varargin)
            %  Check the input size
            if nargin ~=0



            end
        end

        function Temperature =  stepImpl(obj)
            Temperature = single(zeros(1,1));

            if isempty(coder.target)
            elseif coder.target('RtwForRapid')
                % Rapid Accelerator. In this mode, coder.target('Rtw')
                % returns true as well, so it is important to check for
                % 'RtwForRapid' before checking for 'Rtw'

                %pass
            else
                coder.ceval('stepFunctionDHT11Sensor',coder.ref(Temperature),1);
            end
        end

        function releaseImpl(obj)
            if isempty(coder.target)
            elseif coder.target('RtwForRapid')
                % Rapid Accelerator. In this mode, coder.target('Rtw')
                % returns true as well, so it is important to check for
                % 'RtwForRapid' before checking for 'Rtw'

                %pass
            else

            end
        end
    end

    methods (Access=protected)
        %% Define output properties
        function num = getNumInputsImpl(~)
            num = 0;
        end

        function num = getNumOutputsImpl(~)
            num = 1;
        end

        function varargout = getInputNamesImpl(obj)

        end

        function varargout = getOutputNamesImpl(obj)
            varargout{1} = 'Temperature';
        end

        function flag = isOutputSizeLockedImpl(~,~)
            flag = true;
        end

        function varargout = isOutputFixedSizeImpl(~,~)
            varargout{1} = true;
        end

        function varargout = isOutputComplexImpl(~)
            varargout{1} = false;
        end

        function varargout = getOutputSizeImpl(~)
            varargout{1} = [1,1];
        end

        function varargout = getOutputDataTypeImpl(~)
            varargout{1} = 'single';
        end

        function maskDisplayCmds = getMaskDisplayImpl(obj)
            outport_label = [];
            num = getNumOutputsImpl(obj);
            if num > 0
                outputs = cell(1,num);
                [outputs{1:num}] = getOutputNamesImpl(obj);
                for i = 1:num
                    outport_label = [outport_label 'port_label(''output'',' num2str(i) ',''' outputs{i} ''');' ]; %#ok<AGROW>
                end
            end
            inport_label = [];
            num = getNumInputsImpl(obj);
            if num > 0
                inputs = cell(1,num);
                [inputs{1:num}] = getInputNamesImpl(obj);
                for i = 1:num
                    inport_label = [inport_label 'port_label(''input'',' num2str(i) ',''' inputs{i} ''');' ]; %#ok<AGROW>
                end
            end
            icon = 'DHT11Sensor';
            maskDisplayCmds = [ ...
                ['color(''white'');',...
                'plot([100,100,100,100]*1,[100,100,100,100]*1);',...
                'plot([100,100,100,100]*0,[100,100,100,100]*0);',...
                'color(''blue'');', ...
                ['text(38, 92, ','''',obj.Logo,'''',',''horizontalAlignment'', ''right'');',newline],...
                'color(''black'');'], ...
                ['text(52,50,' [''' ' icon ''',''horizontalAlignment'',''center'');' newline]]   ...
                inport_label ...
                outport_label
                ];
        end

        function sts = getSampleTimeImpl(obj)
            if isequal(obj.SampleTime, -1) || isequal(obj.SampleTime, [-1, 0])
                sts = matlab.system.SampleTimeSpecification('Type', 'Inherited');
            elseif isequal(obj.SampleTime, [0, 1])
                sts = matlab.system.SampleTimeSpecification('Type', 'Fixed In Minor Step');
            else
                if isscalar(obj.SampleTime)
                    sampleTime = obj.SampleTime;
                    offset = 0;
                else
                    sampleTime = obj.SampleTime(1);
                    offset = obj.SampleTime(2);
                end
                sts = matlab.system.SampleTimeSpecification('Type', 'Discrete', ...
                    'SampleTime', sampleTime, 'Offset', offset);
            end
        end
    end

    methods (Static, Access=protected)
        function simMode = getSimulateUsingImpl(~)
            simMode = 'Interpreted execution';
        end

        function isVisible = showSimulateUsingImpl
            isVisible = false;
        end
    end

    methods (Static)
        function name = getDescriptiveName(~)
            name = 'DHT11Sensor';
        end

        function tf = isSupportedContext(~)
            tf = true;
        end

        function updateBuildInfo(buildInfo, context)
            coder.extrinsic('codertarget.targethardware.getTargetHardware');
            isRaccelBuild = strcmp(context.getConfigProp('SystemTargetFile'), 'raccel.tlc');
            if ~isRaccelBuild
                hCS = coder.const(getActiveConfigSet(bdroot));
                targetInfo = coder.const(codertarget.targethardware.getTargetHardware(hCS));

                % Added this env variable to fetch the comm libraries required only for Arduino target.
                % The env variable is cleared at the end of
                % "GenerateWrapperMakefile.m" file.
                if contains(targetInfo.TargetName,'arduinotarget')
                    setenv('Arduino_ML_Codegen_I2C', 'Y');
                end

                filename = mfilename('fullpath');
                [filepath,~,~] = fileparts(filename);

                DriverFiles = {'DHT.cpp','DHT_U.cpp','Adafruit_Sensor.cpp',};
                DriverFilesFolder = 'Dependencies';
                SystemObjFiles = {'DHT11Sensor.cpp'};




                buildInfo.addSourceFiles(SystemObjFiles,filepath);
                buildInfo.addSourceFiles(DriverFiles,fullfile(filepath,DriverFilesFolder));
                buildInfo.addIncludePaths(filepath);
                buildInfo.addIncludePaths(fullfile(filepath,DriverFilesFolder));
            end
        end
    end
end

