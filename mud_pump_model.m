%% Triplex Mud Pump Model: Pressure Pulsation and Valve Wear Detection
% -------------------------------------------------------------------------
% Models a triplex (3-cylinder) single-acting mud pump from first principles:
%   1. Crank-slider kinematics give each piston's velocity.
%   2. Each cylinder only delivers mud on its discharge stroke, so the total
%      flow pulses 3 times per crank revolution.
%   3. The discharge line (plus pulsation dampener) acts as a hydraulic
%      capacitance feeding the drill string and bit, which behaves like an
%      orifice (flow ~ sqrt(pressure)).
%   4. A worn valve on one cylinder leaks part of its stroke, breaking the
%      symmetry between cylinders.
%
% Key idea: a healthy triplex pump only pulses at 3x pump speed (and its
% multiples). A worn valve adds a pulse at 1x pump speed. The ratio
%   Health Index = amplitude at 1x / amplitude at 3x
% is ~0 for a healthy pump and grows with valve wear.
%
% Base MATLAB only (no toolboxes). Run:  mud_pump_model
% Figures and a results table are saved to the "results" folder.
% -------------------------------------------------------------------------

clear; clc; close all;

%% Pump geometry (typical 1600 hp triplex, 6.5 in liners, 12 in stroke)
p.D  = 0.1651;               % liner bore, m (6.5 in)
p.A  = pi*p.D^2/4;           % piston area, m^2
p.r  = 0.3048/2;             % crank radius, m (12 in stroke)
p.L  = 1.2;                  % connecting rod length, m
p.N  = 100;                  % pump speed, strokes per minute (= crank rpm)
p.w  = 2*pi*p.N/60;          % crank speed, rad/s
p.f1 = p.N/60;               % pump (1x) frequency, Hz

%% Hydraulic system
p.P0    = 20e6;                          % design discharge pressure, Pa
p.Qmean = 3*p.A*(2*p.r)*p.N/60;          % ideal mean flow, m^3/s
p.K     = p.Qmean/sqrt(p.P0);            % bit/string flow coefficient
C_none  = 2e-11;                         % line capacitance, no dampener, m^3/Pa
C_damp  = 2e-10;                         % with pulsation dampener, m^3/Pa

%% Simulation settings
p.dt      = 1e-4;                        % time step, s
revTime   = 60/p.N;                      % one crank revolution, s
p.tSettle = 3*revTime;                   % let start-up transient die out
p.T       = p.tSettle + 10*revTime;      % analyse exactly 10 revolutions
t         = (0:round(p.T/p.dt)-1)'*p.dt;
p.noise   = 0.05e6;                      % pressure sensor noise, Pa (1 sd)
worn      = 2;                           % cylinder with the worn valve
rng(1);                                  % repeatable noise

outDir = 'results';
if ~exist(outDir, 'dir'); mkdir(outDir); end

fprintf('Triplex pump: %.1f in liners, %d spm, ideal flow %.0f gpm (%.1f L/s)\n', ...
        p.D/0.0254, p.N, p.Qmean*15850.3, p.Qmean*1000);

%% 1. Healthy pump: flow from each cylinder
[Qc, Q, ~] = run_pump(t, p, 0, C_damp, worn);
show = t < 2*revTime;
fig1 = figure('Color', 'w', 'Position', [100 100 900 450]);
plot(t(show), Qc(show,:)*1000, 'LineWidth', 1); hold on;
plot(t(show), Q(show)*1000, 'k', 'LineWidth', 2);
yline(p.Qmean*1000, '--', 'Mean flow');
xlabel('Time (s)'); ylabel('Flow (L/s)'); grid on;
legend('Cylinder 1', 'Cylinder 2', 'Cylinder 3', 'Total discharge', 'Location', 'eastoutside');
ripple = (max(Q(show)) - min(Q(show)))/p.Qmean*100;
title(sprintf('Healthy triplex pump: total flow ripple = %.0f%% of mean', ripple));
save_fig(fig1, fullfile(outDir, '1_flow_per_cylinder.png'));

%% 2. Discharge pressure: healthy vs worn valve, with and without dampener
leakDemo = 0.30;                         % worn valve loses 30% of its stroke
m = t >= p.tSettle & t < p.tSettle + 3*revTime;
fig2 = figure('Color', 'w', 'Position', [100 100 900 600]);
caps = [C_none, C_damp];
names = {'No pulsation dampener', 'With pulsation dampener'};
for j = 1:2
    [~, ~, Ph] = run_pump(t, p, 0,        caps(j), worn);
    [~, ~, Pw] = run_pump(t, p, leakDemo, caps(j), worn);
    subplot(2,1,j);
    plot(t(m), Ph(m)/1e6, 'LineWidth', 1); hold on;
    plot(t(m), Pw(m)/1e6, 'LineWidth', 1);
    ylabel('Pressure (MPa)'); grid on;
    title(names{j});
    legend('Healthy', sprintf('Worn valve, cyl %d (%.0f%% leak)', worn, leakDemo*100), ...
           'Location', 'eastoutside');
end
xlabel('Time (s)');
save_fig(fig2, fullfile(outDir, '2_pressure_healthy_vs_worn.png'));

%% 3. Frequency spectrum: the worn valve's fingerprint
[~, ~, Ph] = run_pump(t, p, 0,        C_damp, worn);
[~, ~, Pw] = run_pump(t, p, leakDemo, C_damp, worn);
[f, ampH] = pressure_spectrum(t, Ph, p);
[~, ampW] = pressure_spectrum(t, Pw, p);
fig3 = figure('Color', 'w', 'Position', [100 100 900 450]);
plot(f/p.f1, ampH/1e3, 'LineWidth', 1.2); hold on;
plot(f/p.f1, ampW/1e3, 'LineWidth', 1.2);
xlim([0 7]); xticks(0:7);
xlabel('Frequency (multiples of pump speed)'); ylabel('Pressure amplitude (kPa)');
grid on;
legend('Healthy: only 3x and 6x', sprintf('Worn valve: new 1x, 2x peaks'), 'Location', 'northeast');
title('Pressure spectrum (with dampener)');
save_fig(fig3, fullfile(outDir, '3_pressure_spectrum.png'));

%% 4. Sweep valve wear: health index, pressure and efficiency
leaks = (0:0.05:0.5)';
nL = numel(leaks);
HI = zeros(nL, 2); meanP = zeros(nL, 2); pkpk = zeros(nL, 2);
for j = 1:2
    for i = 1:nL
        [~, ~, P] = run_pump(t, p, leaks(i), caps(j), worn);
        [HI(i,j), ~, ~] = health_index(t, P, p);
        mm = t >= p.tSettle;
        meanP(i,j) = mean(P(mm));
        pkpk(i,j)  = max(P(mm)) - min(P(mm));
    end
end
volEff = 1 - leaks/3;

fig4 = figure('Color', 'w', 'Position', [100 100 900 600]);
subplot(2,1,1);
plot(leaks*100, HI(:,1), 'o-', 'LineWidth', 1.2); hold on;
plot(leaks*100, HI(:,2), 's-', 'LineWidth', 1.2);
yline(0.5, 'r--', 'Alarm threshold');
ylabel('Health Index (1x / 3x)'); grid on;
legend('No dampener', 'With dampener', 'Location', 'northwest');
title('Valve Health Index grows with wear');
subplot(2,1,2);
plot(leaks*100, meanP(:,2)/1e6, 'LineWidth', 1.2);
ylabel('Mean pressure (MPa)'); xlabel('Valve leak on one cylinder (%)'); grid on;
title('Mean pressure only drops slowly, so it is a poor early warning');
save_fig(fig4, fullfile(outDir, '4_health_index_sweep.png'));

%% Results table
results = table(leaks*100, volEff*100, meanP(:,2)/1e6, pkpk(:,1)/1e6, pkpk(:,2)/1e6, HI(:,1), HI(:,2), ...
    'VariableNames', {'Leak_pct', 'VolEff_pct', 'MeanP_MPa', 'PkPk_NoDamp_MPa', ...
                      'PkPk_Damp_MPa', 'HI_NoDamp', 'HI_Damp'});
disp(results);
writetable(results, fullfile(outDir, 'valve_wear_results.csv'));
fprintf('Saved figures and results to "%s"\n', outDir);

%% ========================= Local functions =========================

function [Qc, Q, P] = run_pump(t, p, leak, C, worn)
% Simulate pump flow and discharge pressure.
%   leak : fraction of the worn cylinder's stroke lost (0 = healthy)
%   C    : hydraulic capacitance of discharge line + dampener, m^3/Pa
    n = numel(t);
    phases = [0, 2*pi/3, 4*pi/3];          % cylinders 120 degrees apart
    Qc = zeros(n, 3);
    for k = 1:3
        v = piston_velocity(p.w*t - phases(k), p);
        q = p.A*max(v, 0);                 % delivers only on discharge stroke
        if k == worn
            q = q*(1 - leak);              % worn valve leaks part of the stroke
        end
        Qc(:, k) = q;
    end
    Q = sum(Qc, 2);

    % Discharge line: C dP/dt = Q_pump - Q_bit,  Q_bit = K sqrt(P)
    P = zeros(n, 1);
    P(1) = p.P0*(1 - leak/3)^2;            % start near the new steady state
    for i = 2:n
        Qout = p.K*sqrt(max(P(i-1), 0));
        P(i) = P(i-1) + p.dt*(Q(i-1) - Qout)/C;
    end
    P = P + p.noise*randn(n, 1);           % pressure transducer noise
end

function v = piston_velocity(theta, p)
% Exact crank-slider piston velocity (positive = discharge stroke).
    s = sin(theta);
    c = cos(theta);
    lam = p.r/p.L;
    v = p.r*p.w*(s + lam*s.*c./sqrt(1 - lam^2*s.^2));
end

function [f, amp] = pressure_spectrum(t, P, p)
% One-sided amplitude spectrum of the settled pressure signal (Hann window).
    m = t >= p.tSettle - p.dt/2;
    x = P(m) - mean(P(m));
    n = numel(x);
    win = 0.5*(1 - cos(2*pi*(0:n-1)'/(n-1)));
    X = fft(x.*win);
    half = floor(n/2) + 1;
    amp = abs(X(1:half))*4/n;              % x4/n corrects for the Hann window
    f = (0:half-1)'/(n*p.dt);
end

function [HI, a1, a3] = health_index(t, P, p)
% Ratio of the 1x to 3x pump-speed pressure components.
    [f, amp] = pressure_spectrum(t, P, p);
    [~, i1] = min(abs(f - p.f1));
    [~, i3] = min(abs(f - 3*p.f1));
    a1 = amp(i1);
    a3 = amp(i3);
    HI = a1/a3;
end

function save_fig(fig, fileName)
    set(fig, 'PaperPositionMode', 'auto');
    print(fig, fileName, '-dpng', '-r150');
end
