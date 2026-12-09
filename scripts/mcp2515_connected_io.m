function [tx, temperature, fault, frameCount] = mcp2515_connected_io(previousRx, time)
% One MCP2515 SPI transaction per Simulink tick. previousRx belongs to
% the command sent on the previous tick, via the SPI feedback Unit Delay.
persistent phase lastFrame raw sensorOK count
if isempty(phase)
    phase = uint8(0);
    lastFrame = -Inf;
    raw = NaN;
    sensorOK = false;
    count = uint32(0);
end

tx = zeros(9,1,'uint8');
switch phase
    case 0
        tx(1) = uint8(192); % RESET
        phase = uint8(1);
    case 1
        tx(1:2) = uint8([3;14]); % READ CANSTAT
        phase = uint8(2);
    case 2
        if bitand(previousRx(3),uint8(224)) == 128
            % WRITE CNF3, CNF2, CNF1, CANINTE, CANINTF, EFLG and the
            % following reserved byte (written as zero).
            % Timing bytes match the Uno 1 mcp_can setting for 8 MHz / 125 kbit/s.
            tx(:) = uint8([2;40;131;229;129;0;0;0;0]);
            phase = uint8(3);
        else
            tx(1) = uint8(192);
            phase = uint8(1);
        end
    case 3
        % BIT MODIFY: receive all in RXB0 with rollover to RXB1.
        tx(1:4) = uint8([5;96;100;100]);
        phase = uint8(4);
    case 4
        tx(1:4) = uint8([5;112;96;96]);
        phase = uint8(5);
    case 5
        tx(1:4) = uint8([5;15;224;0]); % CANCTRL: normal mode
        phase = uint8(6);
    case 6
        tx(1:2) = uint8([3;14]);
        phase = uint8(7);
    case 7
        if bitand(previousRx(3),uint8(224)) == 0
            tx(1) = uint8(160); % READ STATUS
            phase = uint8(8);
        else
            tx(1) = uint8(192);
            phase = uint8(1);
        end
    case 8
        status = previousRx(2);
        if bitand(status,uint8(1)) ~= 0
            tx(1) = uint8(144); % READ RX BUFFER 0, starting at SIDH
            phase = uint8(9);
        elseif bitand(status,uint8(2)) ~= 0
            tx(1) = uint8(148); % READ RX BUFFER 1, starting at SIDH
            phase = uint8(9);
        else
            tx(1) = uint8(160);
        end
    otherwise
        % SIDH=0x20 and SIDL[7:5]=0 encode the standard ID 0x100.
        standardData = bitand(previousRx(3),uint8(248)) == 0;
        if previousRx(2) == 32 && standardData && ...
                bitand(previousRx(6),uint8(79)) == 3
            raw = double(previousRx(7));
            % The validity byte is read in a ninth SPI transfer byte.
            sensorOK = previousRx(9) == 1 && raw <= 50;
            lastFrame = time;
            count = count + uint32(1);
        end
        tx(1) = uint8(160);
        phase = uint8(8);
end

temperature = raw;
fault = uint8(0);
if time - lastFrame >= 7
    fault = uint8(1);
elseif ~sensorOK
    fault = uint8(2);
end
frameCount = count;
end
