function D = generate_mill_diagnostics(data, opts)
%GENERATE_MILL_DIAGNOSTICS Синтетический слой токовой, вибрационной и
% акустической диагностики для модели SAG-мельницы ME-milling-circuit.
%
% Вход data — MATLAB table со столбцами:
%   time   — время (единицы времени сохраняются как есть);
%   Pmill  — потребляемая мощность мельницы, кВт;
%   JT     — доля заполнения мельницы;
%   alpha_r (необязательно) — доля крупных кусков в питании.
%
% Результат D содержит тренды диагностических признаков и эталонные
% высокочастотные окна «исправное состояние / дефект». Сигналы синтетические:
% это демонстрационные модели, а не измерения реального оборудования.
%
% Совместимость: MATLAB с поддержкой table (без дополнительных toolbox).

if nargin < 2 || isempty(opts)
    opts = struct();
end
if ~istable(data)
    error('data должен быть MATLAB table.');
end
if ~any(strcmp('time', data.Properties.VariableNames)) || ...
   ~any(strcmp('Pmill', data.Properties.VariableNames)) || ...
   ~any(strcmp('JT', data.Properties.VariableNames))
    error('В data обязательны столбцы time, Pmill и JT.');
end

% Значения ниже являются настраиваемыми демонстрационными допущениями.
defaults = struct( ...
    'motorVoltageLL_V', 6600, ...       % ЗАМЕНИТЬ по паспорту электродвигателя
    'motorPowerFactor', 0.90, ...
    'motorEfficiency', 0.95, ...
    'lineFrequency_Hz', 50, ...
    'shaftSpeed_rpm', 10, ...           % ЗАМЕНИТЬ по данным привода
    'bearingDefectFrequency_Hz', 96, ...% ЗАМЕНИТЬ по геометрии подшипника
    'currentSampleRate_Hz', 5000, ...
    'currentWindow_s', 1, ...
    'vibrationSampleRate_Hz', 12800, ...
    'vibrationWindow_s', 10, ...
    'acousticSampleRate_Hz', 16000, ...
    'acousticWindow_s', 2, ...
    'faultStartFraction', 0.70, ...
    'faultScenario', 'all', ...         % all | none | electrical | bearing | liner_wear
    'randomSeed', 17);
fields = fieldnames(defaults);
for k = 1:numel(fields)
    if ~isfield(opts, fields{k}) || isempty(opts.(fields{k}))
        opts.(fields{k}) = defaults.(fields{k});
    end
end

if opts.motorVoltageLL_V <= 0 || opts.motorPowerFactor <= 0 || ...
        opts.motorPowerFactor > 1 || opts.motorEfficiency <= 0 || ...
        opts.motorEfficiency > 1
    error('Проверьте напряжение, cos(phi) и КПД двигателя в opts.');
end
if opts.faultStartFraction <= 0 || opts.faultStartFraction >= 1
    error('faultStartFraction должен находиться строго между 0 и 1.');
end

P = data.Pmill(:);
JT = data.JT(:);
t = data.time(:);
N = numel(t);
if N < 10 || numel(P) ~= N || numel(JT) ~= N
    error('time, Pmill и JT должны иметь одинаковую длину (не менее 10).');
end
if any(~isfinite(P)) || any(~isfinite(JT)) || any(~isfinite(t))
    error('Входные ряды содержат NaN или Inf. Очистите данные перед запуском.');
end
P = max(P, 0);

if any(strcmp('alpha_r', data.Properties.VariableNames))
    alphaR = data.alpha_r(:);
else
    alphaR = 0.465 * ones(N, 1);
end
if numel(alphaR) ~= N
    error('Столбец alpha_r имеет длину, отличную от time.');
end

rng(opts.randomSeed, 'twister');
idxFault = max(2, min(N, round(N * opts.faultStartFraction)));
severity = zeros(N, 1);
severity(idxFault:end) = linspace(0, 1, N - idxFault + 1)';

scenario = lower(char(opts.faultScenario));
if ~any(strcmp(scenario, {'all','none','electrical','bearing','liner_wear'}))
    error('Неизвестный faultScenario. Используйте all, none, electrical, bearing или liner_wear.');
end
injElectrical = any(strcmp(scenario, {'all','electrical'}));
injBearing = any(strcmp(scenario, {'all','bearing'}));
injLiner = any(strcmp(scenario, {'all','liner_wear'}));

% 1. ТОКОВАЯ ДИАГНОСТИКА
% Оценка линейного тока из трехфазной формулы P=sqrt(3)*U*I*cos(phi)*eta.
% Напряжение, cos(phi) и КПД должны быть уточнены по паспорту двигателя.
Ibase = P * 1000 ./ (sqrt(3) * opts.motorVoltageLL_V * ...
                     opts.motorPowerFactor * opts.motorEfficiency);
if injElectrical
    sI = severity;
else
    sI = zeros(N, 1);
end
phaseGain = [1 + 0.030*sI, 1 - 0.015*sI, 1 - 0.015*sI];
phaseRMS = Ibase .* phaseGain;
Iunbalance = 100 * (max(phaseRMS, [], 2) - min(phaseRMS, [], 2)) ./ ...
             max(mean(phaseRMS, 2), eps);
h5 = 0.020 + 0.035*sI;
h7 = 0.010 + 0.018*sI;
ITHD = 100 * sqrt(h5.^2 + h7.^2);
currentFeatures = table(t, phaseRMS(:,1), phaseRMS(:,2), phaseRMS(:,3), ...
    Iunbalance, ITHD, 'VariableNames', ...
    {'time','IA_RMS_A','IB_RMS_A','IC_RMS_A','I_unbalance_pct','I_THD_est_pct'});

% 2. ВИБРАЦИОННАЯ ДИАГНОСТИКА
if injBearing
    sV = severity;
else
    sV = zeros(N, 1);
end
jtStd = std(JT);
if jtStd < eps, jtStd = 1; end
loadDeviation = abs((JT - mean(JT)) / jtStd);
V_RMS = 0.035 + 0.008*loadDeviation + 0.18*sV; % условные g
V_Kurtosis = 3.0 + 4.5*sV;                    % синтетический тренд
V_Crest = 3.2 + 1.8*sV;
V_BearingBand = 0.02 + 0.25*sV;               % относительный индикатор
vibrationFeatures = table(t, V_RMS, V_Kurtosis, V_Crest, V_BearingBand, ...
    'VariableNames', {'time','V_RMS_g','V_Kurtosis','V_CrestFactor','V_BearingIndicator'});

% 3. АКУСТИЧЕСКАЯ ДИАГНОСТИКА
if injLiner
    sA = severity;
else
    sA = zeros(N, 1);
end
alphaScale = abs(alphaR - mean(alphaR));
if max(alphaScale) > 0, alphaScale = alphaScale / max(alphaScale); end
A_RMS = 0.012 + 0.010*abs(JT) + 0.008*alphaScale + 0.075*sA;
A_dBFS = 20*log10(max(A_RMS, eps));
A_Crest = 3.0 + 2.0*sA;
A_HighBandRatio = min(0.95, 0.20 + 0.55*sA);
acousticFeatures = table(t, A_RMS, A_dBFS, A_Crest, A_HighBandRatio, ...
    'VariableNames', {'time','A_RMS_FS','A_level_dBFS','A_CrestFactor','A_HighBandRatio'});

% Эталонные высокочастотные временные окна до и после введения дефекта.
iHealthy = max(1, round(0.40 * idxFault));
iFault = max(idxFault, min(N, round(0.90 * N)));
healthyLoad = P(iHealthy);
faultLoad = P(iFault);
healthyJT = JT(iHealthy);
faultJT = JT(iFault);
healthyAlpha = alphaR(iHealthy);
faultAlpha = alphaR(iFault);

D = struct();
D.current = currentFeatures;
D.vibration = vibrationFeatures;
D.acoustic = acousticFeatures;
D.time = t;
D.severity = severity;
D.faultStartIndex = idxFault;
D.faultStartTime = t(idxFault);
D.faultScenario = scenario;
D.options = opts;
D.windows.healthyTime = t(iHealthy);
D.windows.faultTime = t(iFault);
D.waveforms.current.healthy = make_current_window(healthyLoad, 0, opts, false);
D.waveforms.current.faulted = make_current_window(faultLoad, 1, opts, injElectrical);
D.waveforms.vibration.healthy = make_vibration_window(0, opts, false);
D.waveforms.vibration.faulted = make_vibration_window(1, opts, injBearing);
D.waveforms.acoustic.healthy = make_acoustic_window(0, healthyJT, healthyAlpha, opts, false);
D.waveforms.acoustic.faulted = make_acoustic_window(1, faultJT, faultAlpha, opts, injLiner);

D.metadata = struct();
D.metadata.signalOrigin = 'SYNTHETIC DEMONSTRATION SIGNALS — NOT FIELD MEASUREMENTS';
D.metadata.currentModel = 'Estimated from Pmill using configurable U_LL, power factor and efficiency';
D.metadata.vibrationModel = 'Synthetic shaft components and optional bearing-defect impulse train';
D.metadata.acousticModel = 'Synthetic impact/noise signal with optional liner-wear impact increase';
D.metadata.note = ['The original process model does not provide these high-frequency channels. ' ...
    'The addon derives demonstrative sensor signals from process trends and configurable assumptions.'];
end

function W = make_current_window(PkW, severity, opts, inject)
fs = opts.currentSampleRate_Hz;
n = max(100, round(fs * opts.currentWindow_s));
t = (0:n-1)' / fs;
w = 2*pi*opts.lineFrequency_Hz;
I = PkW*1000/(sqrt(3)*opts.motorVoltageLL_V*opts.motorPowerFactor*opts.motorEfficiency);
if inject
    gains = [1+0.030*severity, 1-0.015*severity, 1-0.015*severity];
    h5 = 0.020 + 0.035*severity;
    h7 = 0.010 + 0.018*severity;
    modDepth = 0.012*severity;
else
    gains = [1 1 1]; h5 = 0.020; h7 = 0.010; modDepth = 0;
end
X = zeros(n,3);
phase = [0, -2*pi/3, 2*pi/3];
for p = 1:3
    envelope = 1 + modDepth*cos(2*pi*2*0.02*opts.lineFrequency_Hz*t);
    X(:,p) = sqrt(2)*I*gains(p)*envelope .* ...
        (sin(w*t+phase(p)) + h5*sin(5*w*t-5*phase(p)) + ...
         h7*sin(7*w*t+7*phase(p)));
    X(:,p) = X(:,p) + 0.002*max(I,1)*randn(n,1);
end
W = struct('time_s',t,'phaseCurrent_A',X,'sampleRate_Hz',fs, ...
    'phaseRMS_A',sqrt(mean(X.^2,1)));
end

function W = make_vibration_window(severity, opts, inject)
fs = opts.vibrationSampleRate_Hz;
n = max(1000, round(fs * opts.vibrationWindow_s));
t = (0:n-1)' / fs;
shaftHz = opts.shaftSpeed_rpm/60;
x = 0.020*randn(n,1) + 0.025*sin(2*pi*shaftHz*t) + ...
    0.010*sin(2*pi*2*shaftHz*t);
if inject
    x = x + 0.010*severity*sin(2*pi*2*shaftHz*t);
    defectHz = opts.bearingDefectFrequency_Hz;
    pulseStep = max(1, round(fs/max(defectHz,1)));
    impulses = zeros(n,1);
    impulses(1:pulseStep:n) = 1;
    resonanceHz = 3200;
    decayTime = 0.0015;
    r = exp(-1/(decayTime*fs));
    ring = filter(1, [1, -2*r*cos(2*pi*resonanceHz/fs), r^2], impulses);
    x = x + (0.10*severity)*ring;
end
W = struct('time_s',t,'acceleration_g',x,'sampleRate_Hz',fs, ...
    'RMS_g',sqrt(mean(x.^2)),'kurtosis',mean((x-mean(x)).^4)/max(var(x)^2,eps), ...
    'crestFactor',max(abs(x))/max(sqrt(mean(x.^2)),eps));
end

function W = make_acoustic_window(severity, JT, alphaR, opts, inject)
fs = opts.acousticSampleRate_Hz;
n = max(1000, round(fs * opts.acousticWindow_s));
t = (0:n-1)' / fs;
x = 0.006*randn(n,1);
impactRate = 35 + 35*max(JT,0);
numImpacts = min(n, max(1, round(impactRate*opts.acousticWindow_s)));
indices = randperm(n, numImpacts);
impulses = zeros(n,1);
impulses(indices) = 1;
resonanceHz = 2500;
decayTime = 0.0018;
r = exp(-1/(decayTime*fs));
ring = filter(1, [1, -2*r*cos(2*pi*resonanceHz/fs), r^2], impulses);
if inject
    impactGain = 0.045 + 0.18*severity + 0.02*abs(alphaR);
else
    impactGain = 0.045 + 0.02*abs(alphaR);
end
x = x + impactGain*ring;
rmsValue = sqrt(mean(x.^2));
W = struct('time_s',t,'acousticSignal_FS',x,'sampleRate_Hz',fs, ...
    'RMS_FS',rmsValue,'level_dBFS',20*log10(max(rmsValue,eps)), ...
    'crestFactor',max(abs(x))/max(rmsValue,eps));
end
