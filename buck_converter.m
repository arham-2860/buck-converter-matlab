% 1. Clean up
model = 'BuckModel_Lab12';
close_system(model, 0); 
if exist(model, 'file') == 4
    bdclose(model);
    delete([model '.slx']);
end

new_system(model);
open_system(model);

disp("Building Lab 12 Model (5V, 10kHz) with I_out...");

%% 2. LAB 12 PARAMETERS
R_val = '1';          % Resistance (1 Ohm)
L_val = '0.5e-3';     % Inductance (0.5 mH)
C_val = '940e-6';     % Capacitance (940 uF)
Vin_val = '5';        % Input Voltage (5 V)
Freq_sw = 10000;      % Switching Freq (10 KHz)
Duty_Cycle = 50;      % Duty Cycle (50%)
Period_val = sprintf('%0.5e', 1/Freq_sw);

%% 3. Define Libraries
lib_source    = 'powerlib/Electrical Sources/DC Voltage Source';
lib_ground    = 'powerlib/Elements/Ground';
lib_mosfet    = 'powerlib/Power Electronics/Mosfet';
lib_diode     = 'powerlib/Power Electronics/Diode';
lib_rlc       = 'powerlib/Elements/Series RLC Branch';
lib_i_meas    = 'powerlib/Measurements/Current Measurement';
lib_v_meas    = 'powerlib/Measurements/Voltage Measurement';
lib_powergui  = 'powerlib/powergui';
lib_scope     = 'simulink/Sinks/Scope';
lib_pulse     = 'simulink/Sources/Pulse Generator';

%% 4. Add Components

% --- PowerGUI ---
add_block(lib_powergui, [model '/powergui'], 'Position', [15, 15, 90, 50]);
set_param([model '/powergui'], 'SimulationMode', 'Discrete');
set_param([model '/powergui'], 'SampleTime', '1e-6'); 

% --- DC Input Source (Vs = 5V) ---
add_block(lib_source, [model '/Vs'], 'Position',[50 150 130 190]);
set_param([model '/Vs'], 'Amplitude', Vin_val);

% --- MOSFET (Switch S) ---
add_block(lib_mosfet, [model '/S'], 'Position',[200 130 260 185]);
set_param([model '/S'], 'Ron', '0.001');

% --- Pulse Generator (PWM) ---
add_block(lib_pulse, [model '/PWM_Gate'], ...
    'Position',[100 230 150 260], ...
    'Period', Period_val, ...   
    'PulseWidth', num2str(Duty_Cycle), ...
    'Amplitude', '10');

% --- Diode (D) ---
add_block(lib_diode, [model '/D'], 'Position',[300 220 340 275]);
set_param([model '/D'], 'Orientation', 'up');
set_param([model '/D'], 'Ron', '0.001');

% --- Inductor (L) ---
add_block(lib_rlc, [model '/L'], 'Position',[400 140 460 180]);
set_param([model '/L'], 'BranchType','L', 'Inductance', L_val);

% --- Capacitor (C) ---
add_block(lib_rlc, [model '/C'], 'Position',[550 220 590 270]);
set_param([model '/C'], 'BranchType','C', 'Capacitance', C_val);
set_param([model '/C'], 'Orientation', 'down');

% --- Load Resistor (R) ---
add_block(lib_rlc, [model '/R'], 'Position',[750 220 790 270]); % Shifted right for Ammeter
set_param([model '/R'], 'BranchType','R', 'Resistance', R_val);
set_param([model '/R'], 'Orientation', 'down');

% --- Ground ---
add_block(lib_ground, [model '/GND'], 'Position',[300 350 340 380]);

% --- Measurements ---
add_block(lib_v_meas, [model '/Vo_Meas'], 'Position',[850 220 890 260]);
add_block(lib_scope, [model '/Scope_Vo'], 'Position',[950 150 1000 190]);

% NEW: Current Measurement (Io)
add_block(lib_i_meas, [model '/Io_Meas'], 'Position', [650 210 700 250]); % Between Node and R
add_block(lib_scope, [model '/Scope_Io'], 'Position', [950 250 1000 290]);

%% 5. Wiring Connections
get_ph  = @(path) get_param(path, 'PortHandles');
get_pm  = @(path) [get_ph(path).LConn get_ph(path).RConn]; 
get_out = @(path) get_ph(path).Outport;
get_in  = @(path) get_ph(path).Inport;

h_Vs   = get_pm([model '/Vs']);
h_S    = get_pm([model '/S']);
h_D    = get_pm([model '/D']);
h_L    = get_pm([model '/L']);
h_C    = get_pm([model '/C']);
h_R    = get_pm([model '/R']);
h_Vo   = get_pm([model '/Vo_Meas']);
h_Io   = get_pm([model '/Io_Meas']); % [In, Out]
h_GND  = get_pm([model '/GND']);

h_Gate = get_out([model '/PWM_Gate']);
h_S_G  = get_in([model '/S']);
h_Vo_S = get_out([model '/Vo_Meas']);
h_Io_S = get_out([model '/Io_Meas']);
h_ScpVo = get_in([model '/Scope_Vo']);
h_ScpIo = get_in([model '/Scope_Io']);

% Power Stage
add_line(model, h_Vs(2), h_S(1));      % Vs+ -> Drain
add_line(model, h_Gate(1), h_S_G(1));  % Gate Signal
add_line(model, h_S(2), h_L(1));       % Source -> Inductor
add_line(model, h_S(2), h_D(2));       % Source -> Diode Cathode

% Inductor Output Node
add_line(model, h_L(2), h_C(1));       % Inductor -> Cap Top
add_line(model, h_L(2), h_Io(1));      % Inductor -> Ammeter In (Towards Load)
add_line(model, h_L(2), h_Vo(1));      % Inductor -> Voltmeter +

% Load Branch
add_line(model, h_Io(2), h_R(1));      % Ammeter Out -> Resistor Top

% Return Path
add_line(model, h_Vs(1), h_GND(1));
add_line(model, h_D(1), h_GND(1));
add_line(model, h_C(2), h_GND(1));
add_line(model, h_R(2), h_GND(1));
add_line(model, h_Vo(2), h_GND(1));

% Scopes
add_line(model, h_Vo_S(1), h_ScpVo(1));
add_line(model, h_Io_S(1), h_ScpIo(1));

% --- Simulation Configuration ---
set_param(model, 'StopTime', '0.1');

try Simulink.BlockDiagram.arrangeSystem(model); catch, end
save_system(model);

%% 6. THEORETICAL VALUES (Calculated)
L = str2double(L_val);
C = str2double(C_val);
R = str2double(R_val);
Vin = str2double(Vin_val);

wn = 1 / sqrt(L*C);              
zeta = 1 / (2 * R * C * wn);     
Tp = pi / (wn * sqrt(1 - zeta^2)); 
OS = 100 * exp((-zeta*pi)/sqrt(1-zeta^2)); 

V_steady = Vin * 0.5;
I_steady = V_steady / R;

fprintf('\n--- LAB 12 RESULTS (Theoretical) ---\n');
fprintf('Natural Frequency (wn): %.2f rad/s\n', wn);
fprintf('Damping Ratio (zeta):   %.4f\n', zeta);
fprintf('Peak Time (Tp):         %.4f s (%.2f ms)\n', Tp, Tp*1000);
fprintf('Percent Overshoot:      %.2f %%\n', OS);
fprintf('Steady State V_out:     %.2f V\n', V_steady);
fprintf('Steady State I_out:     %.2f A\n', I_steady);
fprintf('------------------------------------\n');
disp("âœ" Lab 12 Model Created. Check Scope_Vo and Scope_Io.");

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"onright"}
%---
