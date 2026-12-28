%% Coilgun Strømanalyse - IGBT slukkes ved 2.0 ms, simulering løber videre til 4.0 ms
%  Oscilloskop (Ch 2) i Ampere vs. Simulering
clear; clc; close all;

% --- Indstillinger ---
scope_files   = {'scope_18.csv', 'scope_20.csv', 'scope_23.csv'};
V_tests       = [110, 90, 60];      % Bankspænding for de 3 målinger [V]
N_ref         = 225;                % Reference-vindingstal til Figur 1 og 2

n_wires       = 2;                  % Ekstra ledninger i serie med shunten
wire_len      = 0.25;               % Længde pr. ledning [m]
wire_area     = 1.0e-6;             % Tværsnit [m^2] (1 mm^2)
R_wires       = n_wires * 1.68e-8 * wire_len / wire_area;   % = 8.4 mOhm
R_shunt_cases = [10e-3, 10e-3 + R_wires];   % Shunt-modstande der køres [Ohm]: nominel, og nominel + ledninger
case_tags     = {'10mOhm', '10mOhm_plus_wires'};  % Bruges i filnavne
remove_offset = true;               % Trækker DC-offset før t = 0 fra (~0.32-0.35 V)
t_off         = 2.0e-3;             % IGBT'en slukkes (FIRE går lav) [s]
t_end         = 4.0e-3;             % Slut på simulering og plot [s]

% --- Slukkekredsløb (Coil_IGBT.kicad_sch) ---
% Når Q1 slukker, løber spolestrømmen coil- -> R1 -> D1 -> bank+ -> coil+.
% Banken sidder på samme knude som begge ender af løkken, så den aflades
% ikke mere efter t_off. D2 (GND -> bank+) holder strømmen i gang, hvis
% banken skulle blive tom før t_off.
R1_fw         = 2.2;                % R1 i frihjulsvejen [Ohm]
Vf_D          = 1.0;                % Fremspænding D1/D2 (STTH6006W) [V] - estimat, tjek datasheet

% --- Faste parametre fra jeres simuleringsmodel ---
N_cap        = 4;
C_bank       = N_cap * 1000e-6;     % 4000 uF
R_sys        = (0.12 / N_cap) + 0.05; % 0.08 Ohm
l_coil       = 0.04;                % 40 mm
d_tube       = 0.013;               % 13 mm
r_i          = d_tube / 2;
d_wire       = 1.0e-3;              % 1.0 mm
d_pitch      = 1.0e-3;
rho_cu       = 1.68e-8;
A_wire       = pi * (d_wire/2)^2;
N_per_lay    = l_coil / d_pitch;

m_proj       = 8.3e-3;              % 8.3 g
d_proj       = 12.7e-3;             % 12.7 mm
V_proj       = (4/3) * pi * (d_proj/2)^3;
B_sat        = 1.8;                 % [T]
mu_r         = 1000;
chi_eff      = 3*(mu_r - 1) / (mu_r + 2);
mu0          = 4*pi*1e-7;
x0           = -(l_coil / 2);       % -20 mm (spolens indgang)

base.C       = C_bank;
base.R_sys   = R_sys;
base.l       = l_coil;
base.r_i     = r_i;
base.d_pitch = d_pitch;
base.rho_cu  = rho_cu;
base.A_wire  = A_wire;
base.N_lay   = N_per_lay;
base.m       = m_proj;
base.V_p     = V_proj;
base.B_sat   = B_sat;
base.chi_eff = chi_eff;
base.mu0     = mu0;
base.R1      = R1_fw;
base.Vf      = Vf_D;

% --- Alt herunder køres én gang pr. shunt-modstand ---
for ic = 1:numel(R_shunt_cases)
scale_A_per_V = 1 / R_shunt_cases(ic);      % [A/V]
tag           = case_tags{ic};
fprintf('\n########## Shunt %.1f mOhm (%.1f A/V) ##########\n', R_shunt_cases(ic)*1e3, scale_A_per_V);

% --- Indlæs oscilloskopdata (kun Channel 2), nulstil offset, skaler til A og beskær til [0, t_end] ---
meas = cell(1, numel(scope_files));
for i = 1:numel(scope_files)
    raw  = readmatrix(scope_files{i}, 'NumHeaderLines', 2);
    t_ms = raw(:, 1) * 1e3;
    ch2  = raw(:, end);             % Channel 2 er sidste kolonne i alle 3 filer

    valid = ~isnan(t_ms) & ~isnan(ch2);
    t_ms  = t_ms(valid);
    ch2   = ch2(valid);

    if remove_offset
        ch2 = ch2 - mean(ch2(t_ms < -0.5));
    end

    % Beskær rent til [0, t_end] og omregn fra V til A
    keep  = (t_ms >= 0) & (t_ms <= t_end*1e3);
    t_cut_ms = t_ms(keep);
    I_meas   = ch2(keep) * scale_A_per_V;

    [I_pk, idx_pk] = max(I_meas);

    meas{i}.t_ms = t_cut_ms;
    meas{i}.I    = I_meas;
    meas{i}.I_pk = I_pk;
    meas{i}.t_pk = t_cut_ms(idx_pk);
end

% FIGUR 1: Simuleret strøm-sweep ved 110 V, 90 V og 60 V (N = N_ref, IGBT off ved t_off)
sim_V  = cell(1, numel(V_tests));
v_cols = [0.4660 0.6740 0.1880; 0.8500 0.3250 0.0980; 0.0000 0.4470 0.7410];

fig1 = figure('Name', ['Voltage Sweep Current (0-4 ms), ' tag], ...
              'Color', 'w', 'Position', [80, 120, 820, 450]);
hold on; grid on; box on;

fprintf('=== Spændingssweep ved N = %d (0 til %.1f ms, IGBT off ved %.1f ms) ===\n', ...
    N_ref, t_end*1e3, t_off*1e3);
for i = 1:numel(V_tests)
    [t_sim, I_sim, L_ref, ~, info] = runCurrentSim(N_ref, V_tests(i), x0, t_off, t_end, base);
    [I_pk, idx_s]                  = max(I_sim);
    t_pk                           = t_sim(idx_s) * 1e3;

    sim_V{i}.t_ms = t_sim * 1e3;
    sim_V{i}.I    = I_sim;
    sim_V{i}.I_pk = I_pk;
    sim_V{i}.t_pk = t_pk;

    plot(t_sim*1e3, I_sim, 'LineWidth', 1.8, 'Color', v_cols(i, :), ...
        'DisplayName', sprintf('%d V (peak %.1f A @ %.2f ms)', V_tests(i), I_pk, t_pk));
    fprintf('%3d V -> Sim peak: %6.1f A @ %.2f ms | Målt peak: %6.1f A @ %.2f ms\n', ...
        V_tests(i), I_pk, t_pk, meas{i}.I_pk, meas{i}.t_pk);
    fprintf('       Ved cut: I = %6.1f A, Vbank = %5.1f V, Vce,peak = %5.0f V | v_cut = %.2f m/s, v_slut = %.2f m/s\n', ...
        info.I_cut, info.Vc_cut, info.Vce_pk, info.v_cut, info.v_end);
end
xline(t_off*1e3, 'k--', 'IGBT off', 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'middle');

xlabel('Time [ms]', 'FontSize', 11);
ylabel('Coil current I(t) [A]', 'FontSize', 11);
title(sprintf('Simulated Coil Current at 110 V, 90 V, and 60 V (N = %d, L = %.0f \\muH, IGBT off at %.1f ms)', ...
    N_ref, L_ref*1e6, t_off*1e3), 'FontSize', 12);
xlim([0, t_end*1e3]);
ylim([0, sim_V{1}.I_pk * 1.15]);
legend('Location', 'northeast', 'FontSize', 10);
exportgraphics(fig1, ['Voltage_Sweep_Current_Cut2ms_Ext_' tag '.png'], 'Resolution', 300);

% FIGUR 2: Oscilloskop (Ch 2 i Ampere) vs. Simulering for 110 V, 90 V og 60 V
fig2 = figure('Name', ['Scope vs Simulation in Amps (0-4 ms), ' tag], ...
              'Color', 'w', 'Position', [100, 60, 880, 760]);

for i = 1:numel(V_tests)
    subplot(3, 1, i);
    plot(meas{i}.t_ms, meas{i}.I, 'LineWidth', 1.5, 'Color', [0.0000 0.4470 0.7410], ...
        'DisplayName', sprintf('Measured Ch 2, %.1f mOhm shunt ', R_shunt_cases(ic)*1e3));
    hold on;
    plot(sim_V{i}.t_ms, sim_V{i}.I, '--', 'LineWidth', 1.8, 'Color', [0.8500 0.3250 0.0980], ...
        'DisplayName', sprintf('Simulated N=%d', N_ref));
    xline(t_off*1e3, 'k--', 'HandleVisibility', 'off');

    grid on; box on;
    xlim([0, t_end*1e3]);
    ylim([min(0, min(meas{i}.I)*1.15), max(meas{i}.I_pk, sim_V{i}.I_pk) * 1.15]);
    xlabel('Time [ms]');
    ylabel('Coil current [A]');
    title(sprintf('Coil Current at %d V (%s vs. Simulation, 0--%.1f ms, IGBT off at %.1f ms)', ...
        V_tests(i), strrep(scope_files{i}, '_', '\_'), t_end*1e3, t_off*1e3));
    legend('Location', 'northeast');
end

exportgraphics(fig2, ['Scope_vs_Sim_Current_Cut2ms_Ext_' tag '.png'], 'Resolution', 300);

% FIGUR 3: Sweep N = 200 til 250 (trin på 10) mod målt 110 V-puls (i Ampere, 0-4 ms)
idx_cmp  = 1;                       % 1 = 110 V (scope_18), 2 = 90 V (scope_20), 3 = 60 V (scope_23)
V_cmp    = V_tests(idx_cmp);
N_sweep  = 200:10:250;
cmap     = lines(numel(N_sweep));

fprintf('\n=== Sweep N = 200..250 ved %d V mod %s (målt peak = %.1f A @ %.3f ms) ===\n', ...
    V_cmp, scope_files{idx_cmp}, meas{idx_cmp}.I_pk, meas{idx_cmp}.t_pk);
fprintf('%5s | %8s | %7s | %8s | %8s | %9s | %8s\n', ...
    'N', 'L_air', 'R_coil', 'I_peak', 't_peak', 'dt_peak', 'I_cut');
fprintf('%5s | %8s | %7s | %8s | %8s | %9s | %8s\n', ...
    '[#]', '[uH]', '[Ohm]', '[A]', '[ms]', '[ms]', '[A]');
fprintf('%s\n', repmat('-', 1, 72));

fig3 = figure('Name', ['Sweep N = 200-250 vs Measured Current (0-4 ms), ' tag], ...
              'Color', 'w', 'Position', [140, 100, 860, 480]);
hold on; grid on; box on;

max_y = meas{idx_cmp}.I_pk;
for k = 1:numel(N_sweep)
    N = N_sweep(k);
    [t_sim, I_sim, L_air, R_coil, info] = runCurrentSim(N, V_cmp, x0, t_off, t_end, base);
    [I_pk, idx_pk] = max(I_sim);
    t_pk           = t_sim(idx_pk) * 1e3;
    max_y          = max(max_y, I_pk);

    plot(t_sim*1e3, I_sim, 'LineWidth', 1.6, 'Color', cmap(k, :), ...
        'DisplayName', sprintf('Sim N = %d (%.0f \\muH, %.1f A @ %.2f ms)', N, L_air*1e6, I_pk, t_pk));

    fprintf('%5d | %8.1f | %7.3f | %8.1f | %8.3f | %+9.3f | %8.1f\n', ...
        N, L_air*1e6, R_coil, I_pk, t_pk, t_pk - meas{idx_cmp}.t_pk, info.I_cut);
end

plot(meas{idx_cmp}.t_ms, meas{idx_cmp}.I, 'k-', 'LineWidth', 1.9, ...
    'DisplayName', sprintf('Measured %d V, %.1f mOhm shunt (%.1f A @ %.2f ms)', V_cmp, R_shunt_cases(ic)*1e3, meas{idx_cmp}.I_pk, meas{idx_cmp}.t_pk));
xline(t_off*1e3, 'k--', 'IGBT off', 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'middle');

xlabel('Time [ms]', 'FontSize', 11);
ylabel('Coil current I(t) [A]', 'FontSize', 11);
title(sprintf('Turn-Count Sweep (N = 200 to 250) vs. Measured Pulse at %d V (0--%.1f ms)', ...
    V_cmp, t_end*1e3), 'FontSize', 12);
xlim([0, t_end*1e3]);
ylim([0, max_y * 1.15]);
legend('Location', 'northeast', 'FontSize', 9);
exportgraphics(fig3, ['Sweep_200_250_vs_Scope_Cut2ms_Ext_' tag '.png'], 'Resolution', 300);

end   % shunt-løkke

%% --- Lokale hjælpefunktioner ---

function [t_all, I_all, L_air, R_coil, info] = runCurrentSim(N, V0, x0, t_off, t_end, base)
    n_lay  = N / base.N_lay;
    b      = n_lay * base.d_pitch;
    r_o    = base.r_i + b;
    r_avg  = base.r_i + b / 2;

    L_air  = (31.5e-6 * r_avg^2 * N^2) / (6*r_avg + 9*base.l + 10*b);
    l_wire = N * 2 * pi * r_avg;
    R_coil = base.rho_cu * l_wire / base.A_wire;

    p.N       = N;
    p.l       = base.l;
    p.r_i     = base.r_i;
    p.r_o     = r_o;
    p.L_air   = L_air;
    p.R_coil  = R_coil;
    p.R_tot   = R_coil + base.R_sys;    % IGBT on: spole + bank-ESR + ledninger
    p.R1      = base.R1;                % IGBT off: frihjulssløjfe = spole + R1 + D1
    p.Vf      = base.Vf;
    p.C       = base.C;
    p.m       = base.m;
    p.V_p     = base.V_p;
    p.B_sat   = base.B_sat;
    p.chi_eff = base.chi_eff;
    p.mu0     = base.mu0;

    y0   = [x0; 0; 0; V0];              % [position; hastighed; strøm; bankspænding]
    optA = odeset('RelTol', 1e-6, 'AbsTol', 1e-8, 'Events', @evDischarge);
    optB = odeset('RelTol', 1e-6, 'AbsTol', 1e-8, 'Events', @evCurrentZero);

    % Fase 1 (mode 1): IGBT tændt, banken aflades gennem spolen, 0 -> t_off
    [t1, y1, ~, ~, ie] = ode45(@(t, y) coilgunODE(t, y, p, 1), [0 t_off], y0, optA);
    t_all = t1;
    y_all = y1;
    tL    = t1(end);
    yL    = y1(end, :).';
    alive = true;

    if ~isempty(ie) && ie(end) == 2
        alive = false;                  % strømmen er død før t_off
    elseif ~isempty(ie) && ie(end) == 1
        % Fase 2 (mode 2): banken er tom før t_off, D2 holder strømmen i gang
        yL(4) = 0;
        if tL < t_off
            [t2, y2, ~, ~, ie2] = ode45(@(t, y) coilgunODE(t, y, p, 2), [tL t_off], yL, optB);
            t_all = [t_all; t2(2:end)];
            y_all = [y_all; y2(2:end, :)];
            tL    = t2(end);
            yL    = y2(end, :).';
            if ~isempty(ie2), alive = false; end
        end
    end

    % Fase 3 (mode 3): IGBT slukket, strømmen frihjuler gennem R1 og D1
    info.I_cut = NaN;  info.Vc_cut = NaN;  info.Vce_pk = NaN;  info.v_cut = NaN;
    if alive && tL >= t_off - 1e-12
        info.I_cut  = yL(3);
        info.Vc_cut = yL(4);
        info.v_cut  = yL(2);
        info.Vce_pk = yL(4) + p.Vf + yL(3) * p.R1;   % Vce lige efter slukning (flyback-clamp)
        [t3, y3, ~, ~, ~] = ode45(@(t, y) coilgunODE(t, y, p, 3), [t_off t_end], yL, optB);
        t_all = [t_all; t3(2:end)];
        y_all = [y_all; y3(2:end, :)];
    end

    % Strømmen er slukket før t_end: hold I = 0, projektilet triller videre
    if t_all(end) < t_end
        dt      = t_end - t_all(end);
        y_last  = y_all(end, :);
        y_last(1) = y_last(1) + y_last(2) * dt;
        y_last(3) = 0;
        t_all   = [t_all; t_end];
        y_all   = [y_all; y_last];
    end

    I_all      = max(y_all(:, 3), 0);
    info.v_end = y_all(end, 2);
    info.x_end = y_all(end, 1);
end

function dydt = coilgunODE(~, y, p, mode)
    x  = y(1);
    v  = y(2);
    I  = max(y(3), 0);
    Vc = y(4);

    [beta, dbeta_dx] = thickSolenoidAxis(x, p.N, p.l, p.r_i, p.r_o, p.mu0);

    Bx = I * beta;
    u  = (p.chi_eff * Bx) / p.B_sat;

    M     = (p.B_sat / p.mu0) * tanh(u);
    dM_dB = (p.chi_eff / p.mu0) * sech(u).^2;

    Fx = p.V_p * M * I * dbeta_dx;
    a  = Fx / p.m;

    L_diff = p.L_air + p.V_p * dM_dB * (beta^2);
    E_back = p.V_p * (M + Bx * dM_dB) * dbeta_dx * v;

    switch mode
        case 1      % IGBT tændt: bank -> spole -> IGBT -> GND
            dIdt  = (Vc - p.R_tot * I - E_back) / L_diff;
            dVcdt = -I / p.C;
        case 2      % IGBT tændt, bank tom: GND -> D2 -> spole -> IGBT
            dIdt  = (-p.Vf - p.R_tot * I - E_back) / L_diff;
            dVcdt = 0;
        case 3      % IGBT slukket: spole -> R1 -> D1 -> tilbage til spolen, banken står stille
            dIdt  = (-p.Vf - (p.R_coil + p.R1) * I - E_back) / L_diff;
            dVcdt = 0;
    end

    dydt = [v; a; dIdt; dVcdt];
end

function [beta, dbeta_dx] = thickSolenoidAxis(x, N, l, r_i, r_o, mu0)
    z1 = x + l / 2;
    z2 = x - l / 2;

    s_o1 = sqrt(r_o^2 + z1.^2);
    s_i1 = sqrt(r_i^2 + z1.^2);
    s_o2 = sqrt(r_o^2 + z2.^2);
    s_i2 = sqrt(r_i^2 + z2.^2);

    ln1  = log((r_o + s_o1) ./ (r_i + s_i1));
    ln2  = log((r_o + s_o2) ./ (r_i + s_i2));

    K        = (mu0 * N) / (2 * l * (r_o - r_i));
    beta     = K * (z1 .* ln1 - z2 .* ln2);
    dbeta_dx = K * ((ln1 + r_i./s_i1 - r_o./s_o1) - (ln2 + r_i./s_i2 - r_o./s_o2));
end

function [value, isterminal, direction] = evDischarge(~, y)
    value      = [y(4); y(3)];          % 1: bank tom, 2: strøm nul
    isterminal = [1; 1];
    direction  = [-1; -1];
end

function [value, isterminal, direction] = evCurrentZero(~, y)
    value      = y(3);
    isterminal = 1;
    direction  = -1;
end
