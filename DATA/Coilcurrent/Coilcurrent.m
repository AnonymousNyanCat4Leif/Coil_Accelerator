%% Coilgun Strømanalyse (cut ved 2.0 ms) - Oscilloskop (Ch 2) i Ampere vs. Simulering
clear; clc; close all;

% --- Indstillinger ---
scope_files   = {'scope_18.csv', 'scope_20.csv', 'scope_23.csv'};
V_tests       = [110, 90, 60];      % Bankspænding for de 3 målinger [V]
N_ref         = 225;                % Reference-vindingstal til Figur 1 og 2

scale_A_per_V = 100;                % Omregning [A/V] (100 A/V = 10 mOhm; ret hvis nødvendigt)
remove_offset = true;               % Trækker DC-offset før t = 0 fra (~0.32-0.35 V)
t_cut         = 2.0e-3;             % Cut-tidspunkt [s] (2.0 ms)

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

% --- Indlæs oscilloskopdata (kun Channel 2), nulstil offset, skaler til A og cut ved 2.0 ms ---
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

    % Beskær rent til [0, t_cut] og omregn fra V til A
    keep  = (t_ms >= 0) & (t_ms <= t_cut*1e3);
    t_cut_ms = t_ms(keep);
    I_meas   = ch2(keep) * scale_A_per_V;

    [I_pk, idx_pk] = max(I_meas);

    meas{i}.t_ms = t_cut_ms;
    meas{i}.I    = I_meas;
    meas{i}.I_pk = I_pk;
    meas{i}.t_pk = t_cut_ms(idx_pk);
end

%% FIGUR 1: Simuleret strøm-sweep ved 110 V, 90 V og 60 V (N = N_ref, cut ved 2.0 ms)
sim_V  = cell(1, numel(V_tests));
v_cols = [0.4660 0.6740 0.1880; 0.8500 0.3250 0.0980; 0.0000 0.4470 0.7410];

fig1 = figure('Name', 'Voltage Sweep Current (0-2 ms)', ...
              'Color', 'w', 'Position', [80, 120, 820, 450]);
hold on; grid on; box on;

fprintf('=== Spændingssweep ved N = %d (0 til %.1f ms) ===\n', N_ref, t_cut*1e3);
for i = 1:numel(V_tests)
    [t_sim, I_sim, L_ref, ~] = runCurrentSim(N_ref, V_tests(i), x0, t_cut, base);
    [I_pk, idx_s]            = max(I_sim);
    t_pk                     = t_sim(idx_s) * 1e3;

    sim_V{i}.t_ms = t_sim * 1e3;
    sim_V{i}.I    = I_sim;
    sim_V{i}.I_pk = I_pk;
    sim_V{i}.t_pk = t_pk;

    plot(t_sim*1e3, I_sim, 'LineWidth', 1.8, 'Color', v_cols(i, :), ...
        'DisplayName', sprintf('%d V (peak %.1f A @ %.2f ms)', V_tests(i), I_pk, t_pk));
    fprintf('%3d V -> Sim peak: %6.1f A @ %.2f ms | Målt peak: %6.1f A @ %.2f ms\n', ...
        V_tests(i), I_pk, t_pk, meas{i}.I_pk, meas{i}.t_pk);
end

xlabel('Time [ms]', 'FontSize', 11);
ylabel('Coil current I(t) [A]', 'FontSize', 11);
title(sprintf('Simulated Coil Current at 110 V, 90 V, and 60 V (N = %d, L = %.0f \\muH)', ...
    N_ref, L_ref*1e6), 'FontSize', 12);
xlim([0, t_cut*1e3]);
ylim([0, sim_V{1}.I_pk * 1.15]);
legend('Location', 'southeast', 'FontSize', 10);
exportgraphics(fig1, 'Voltage_Sweep_Current_Cut2ms.png', 'Resolution', 300);

%% FIGUR 2: Oscilloskop (Ch 2 i Ampere) vs. Simulering for 110 V, 90 V og 60 V
fig2 = figure('Name', 'Scope vs Simulation in Amps (0-2 ms)', ...
              'Color', 'w', 'Position', [100, 60, 880, 760]);

for i = 1:numel(V_tests)
    subplot(3, 1, i);
    plot(meas{i}.t_ms, meas{i}.I, 'LineWidth', 1.5, 'Color', [0.0000 0.4470 0.7410], ...
        'DisplayName', sprintf('Measured Ch 2 (peak %.1f A @ %.2f ms)', meas{i}.I_pk, meas{i}.t_pk));
    hold on;
    plot(sim_V{i}.t_ms, sim_V{i}.I, '--', 'LineWidth', 1.8, 'Color', [0.8500 0.3250 0.0980], ...
        'DisplayName', sprintf('Simulated N=%d (peak %.1f A @ %.2f ms)', N_ref, sim_V{i}.I_pk, sim_V{i}.t_pk));

    grid on; box on;
    xlim([0, t_cut*1e3]);
    ylim([0, max(meas{i}.I_pk, sim_V{i}.I_pk) * 1.15]);
    xlabel('Time [ms]');
    ylabel('Coil current [A]');
    title(sprintf('Coil Current at %d V (%s vs. Simulation, 0--%.1f ms)', ...
        V_tests(i), strrep(scope_files{i}, '_', '\_'), t_cut*1e3));
    legend('Location', 'southeast');
end

exportgraphics(fig2, 'Scope_vs_Sim_Current_Cut2ms.png', 'Resolution', 300);

%% FIGUR 3: Sweep N = 200 til 250 (trin på 10) mod målt 110 V-puls (i Ampere, 0-2 ms)
idx_cmp  = 1;                       % 1 = 110 V (scope_18), 2 = 90 V (scope_20), 3 = 60 V (scope_23)
V_cmp    = V_tests(idx_cmp);
N_sweep  = 200:10:250;
cmap     = lines(numel(N_sweep));

fprintf('\n=== Sweep N = 200..250 ved %d V mod %s (målt peak = %.1f A @ %.3f ms) ===\n', ...
    V_cmp, scope_files{idx_cmp}, meas{idx_cmp}.I_pk, meas{idx_cmp}.t_pk);
fprintf('%5s | %8s | %7s | %8s | %8s | %9s\n', ...
    'N', 'L_air', 'R_coil', 'I_peak', 't_peak', 'dt_peak');
fprintf('%5s | %8s | %7s | %8s | %8s | %9s\n', ...
    '[#]', '[uH]', '[Ohm]', '[A]', '[ms]', '[ms]');
fprintf('%s\n', repmat('-', 1, 60));

fig3 = figure('Name', 'Sweep N = 200-250 vs Measured Current (0-2 ms)', ...
              'Color', 'w', 'Position', [140, 100, 860, 480]);
hold on; grid on; box on;

max_y = meas{idx_cmp}.I_pk;
for k = 1:numel(N_sweep)
    N = N_sweep(k);
    [t_sim, I_sim, L_air, R_coil] = runCurrentSim(N, V_cmp, x0, t_cut, base);
    [I_pk, idx_pk] = max(I_sim);
    t_pk           = t_sim(idx_pk) * 1e3;
    max_y          = max(max_y, I_pk);

    plot(t_sim*1e3, I_sim, 'LineWidth', 1.6, 'Color', cmap(k, :), ...
        'DisplayName', sprintf('Sim N = %d (%.0f \\muH, %.1f A @ %.2f ms)', N, L_air*1e6, I_pk, t_pk));

    fprintf('%5d | %8.1f | %7.3f | %8.1f | %8.3f | %+9.3f\n', ...
        N, L_air*1e6, R_coil, I_pk, t_pk, t_pk - meas{idx_cmp}.t_pk);
end

plot(meas{idx_cmp}.t_ms, meas{idx_cmp}.I, 'k-', 'LineWidth', 1.9, ...
    'DisplayName', sprintf('Measured %d V (%.1f A @ %.2f ms)', V_cmp, meas{idx_cmp}.I_pk, meas{idx_cmp}.t_pk));

xlabel('Time [ms]', 'FontSize', 11);
ylabel('Coil current I(t) [A]', 'FontSize', 11);
title(sprintf('Turn-Count Sweep (N = 200 to 250) vs. Measured Pulse at %d V (0--%.1f ms)', ...
    V_cmp, t_cut*1e3), 'FontSize', 12);
xlim([0, t_cut*1e3]);
ylim([0, max_y * 1.15]);
legend('Location', 'southeast', 'FontSize', 9);
exportgraphics(fig3, 'Sweep_200_250_vs_Scope_Cut2ms.png', 'Resolution', 300);

%% --- Lokale hjælpefunktioner ---

function [t_all, I_all, L_air, R_coil] = runCurrentSim(N, V0, x0, t_cut, base)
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
    p.R_tot   = R_coil + base.R_sys;
    p.C       = base.C;
    p.m       = base.m;
    p.V_p     = base.V_p;
    p.B_sat   = base.B_sat;
    p.chi_eff = base.chi_eff;
    p.mu0     = base.mu0;

    y0    = [x0; 0; 0; V0];
    opts1 = odeset('RelTol', 1e-6, 'AbsTol', 1e-8, 'Events', @evDischarge);
    [t_all, y_all] = ode45(@(t, y) coilgunODE(t, y, p), [0 t_cut], y0, opts1);
    I_all = y_all(:, 3);
end

function dydt = coilgunODE(~, y, p)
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

    dIdt  = (Vc - p.R_tot * I - E_back) / L_diff;
    dVcdt = -I / p.C;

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
    value      = [y(4); y(3)];
    isterminal = [1; 1];
    direction  = [-1; -1];
end
