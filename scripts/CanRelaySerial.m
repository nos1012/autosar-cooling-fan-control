classdef CanRelaySerial < matlab.System
    % USB transport between the Simulink controller and the CAN/relay bridge.
    properties (Nontunable)
        Port = 'COM3'
        Enabled = true
    end
    properties (Access = private)
        Connection
        Pending = ''
        LastClock
        LastReport
        Temperature = 0
        Fault = 1
        RelayOn = NaN
    end
    methods (Access = protected)
        function setupImpl(obj)
            if obj.Enabled
                obj.Connection = serialport(obj.Port,115200,'Timeout',0.5);
            end
            obj.LastClock = tic;
            obj.LastReport = tic;
            obj.Pending = '';
            obj.Temperature = 0;
            obj.Fault = 1;
            obj.RelayOn = NaN;
        end
        function [temperature,fault,relayOn] = stepImpl(obj,fan)
            if ~obj.Enabled
                temperature = 0;
                fault = 1;
                relayOn = NaN;
                return
            end
            pause(max(0,0.2-toc(obj.LastClock)));
            obj.LastClock = tic;
            available = obj.Connection.NumBytesAvailable;
            if available > 0
                obj.Pending = [obj.Pending, char(read(obj.Connection,available,'uint8'))];
                ends = find(obj.Pending == newline);
                first = 1;
                for last = ends
                    line = strtrim(obj.Pending(first:last-1));
                    first = last+1;
                    if ~isempty(regexp(line,'^T,[0-9]{1,3},[0-2],[01]$','once'))
                        values = sscanf(line,'T,%d,%d,%d');
                        obj.Temperature = double(values(1));
                        obj.Fault = double(values(2));
                        obj.RelayOn = double(values(3));
                        obj.LastReport = tic;
                    end
                end
                obj.Pending = obj.Pending(first:end);
                if numel(obj.Pending) > 32, obj.Pending = ''; end
            end
            if toc(obj.LastReport) > 1.5
                obj.Fault = 1;
                obj.RelayOn = NaN;
            end
            command = 'F';
            if ~fan && obj.Fault == 0, command = 'N'; end
            write(obj.Connection,uint8(command),'uint8');
            temperature = obj.Temperature;
            fault = obj.Fault;
            relayOn = obj.RelayOn;
        end
        function releaseImpl(obj)
            if ~isempty(obj.Connection)
                try
                    write(obj.Connection,uint8('F'),'uint8');
                catch
                    % The Uno watchdog handles a disconnected USB link.
                end
                obj.Connection = [];
            end
        end
        function time = getSampleTimeImpl(obj)
            time = createSampleTime(obj,'Type','Discrete','SampleTime',0.2);
        end
        function [a,b,c] = getOutputSizeImpl(~), a=1; b=1; c=1; end
        function [a,b,c] = getOutputDataTypeImpl(~), a='double'; b=a; c=a; end
        function [a,b,c] = isOutputFixedSizeImpl(~), a=true; b=a; c=a; end
        function [a,b,c] = isOutputComplexImpl(~), a=false; b=a; c=a; end
    end
end
