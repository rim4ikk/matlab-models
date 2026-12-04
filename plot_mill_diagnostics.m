function plot_mill_diagnostics(D)
%PLOT_MILL_DIAGNOSTICS Графики трендов, временных сигналов и спектров.

figure('Name','Токовая диагностика SAG-мельницы','Color','w');
subplot(2,1,1);
plot(D.current.time, D.current.IA_RMS_A, 'LineWidth', 1); hold on;
plot(D.current.time, D.current.IB_RMS_A, 'LineWidth', 1);
plot(D.current.time, D.current.IC_RMS_A, 'LineWidth', 1); hold off;
grid on; xlabel('Время'); ylabel('Ток, А');
legend('Фаза A','Фаза B','Фаза C','Location','best');
title('Оценка действующих значений фазных токов');
subplot(2,1,2);
plot(D.current.time, D.current.I_unbalance_pct, 'LineWidth', 1); hold on;
plot(D.current.time, D.current.I_THD_est_pct, 'LineWidth', 1); hold off;
grid on; xlabel('Время'); ylabel('%');
legend('Несимметрия токов','Оценка THD','Location','best');
title('Диагностические признаки токового сигнала');

figure('Name','Вибрационная диагностика SAG-мельницы','Color','w');
subplot(2,1,1);
plot(D.vibration.time, D.vibration.V_RMS_g, 'LineWidth', 1); hold on;
plot(D.vibration.time, D.vibration.V_BearingIndicator, 'LineWidth', 1); hold off;
grid on; xlabel('Время'); ylabel('Условные единицы');
legend('Виброскорость/ускорение RMS, g','Индикатор полосы подшипника','Location','best');
title('Тренды вибрационной диагностики');
subplot(2,1,2);
plot(D.vibration.time, D.vibration.V_Kurtosis, 'LineWidth', 1); hold on;
plot(D.vibration.time, D.vibration.V_CrestFactor, 'LineWidth', 1); hold off;
grid on; xlabel('Время'); ylabel('Безразмерный показатель');
legend('Эксцесс','Коэффициент амплитуды','Location','best');
title('Импульсные признаки вибрации');

figure('Name','Акустическая диагностика SAG-мельницы','Color','w');
subplot(2,1,1);
plot(D.acoustic.time, D.acoustic.A_level_dBFS, 'LineWidth', 1);
grid on; xlabel('Время'); ylabel('Уровень, dBFS');
title('Относительный уровень синтетического акустического сигнала');
subplot(2,1,2);
plot(D.acoustic.time, D.acoustic.A_CrestFactor, 'LineWidth', 1); hold on;
plot(D.acoustic.time, D.acoustic.A_HighBandRatio, 'LineWidth', 1); hold off;
grid on; xlabel('Время'); ylabel('Показатель');
legend('Crest factor','Относительная энергия ВЧ-полосы','Location','best');
title('Акустические диагностические признаки');

plot_window_pair(D.waveforms.current.healthy.time_s, ...
    D.waveforms.current.healthy.phaseCurrent_A(:,1), ...
    D.waveforms.current.faulted.time_s, ...
    D.waveforms.current.faulted.phaseCurrent_A(:,1), ...
    D.waveforms.current.healthy.sampleRate_Hz, 'Ток фазы A', 'А');
plot_window_pair(D.waveforms.vibration.healthy.time_s, ...
    D.waveforms.vibration.healthy.acceleration_g, ...
    D.waveforms.vibration.faulted.time_s, ...
    D.waveforms.vibration.faulted.acceleration_g, ...
    D.waveforms.vibration.healthy.sampleRate_Hz, 'Вибрационный сигнал', 'g');
plot_window_pair(D.waveforms.acoustic.healthy.time_s, ...
    D.waveforms.acoustic.healthy.acousticSignal_FS, ...
    D.waveforms.acoustic.faulted.time_s, ...
    D.waveforms.acoustic.faulted.acousticSignal_FS, ...
    D.waveforms.acoustic.healthy.sampleRate_Hz, 'Акустический сигнал', 'FS');
end

function plot_window_pair(t1, x1, t2, x2, fs, signalName, unitName)
figure('Name',[signalName ' — сравнение'],'Color','w');
subplot(2,2,1);
plot(t1, x1); grid on; xlabel('Время, с'); ylabel(unitName);
title([signalName ': исправное состояние']);
subplot(2,2,2);
plot(t2, x2); grid on; xlabel('Время, с'); ylabel(unitName);
title([signalName ': введённый дефект']);
[f1,a1] = one_sided_spectrum(x1, fs);
[f2,a2] = one_sided_spectrum(x2, fs);
subplot(2,2,3);
plot(f1, a1); grid on; xlabel('Частота, Гц'); ylabel('Амплитуда');
xlim([0 min(fs/2, 5000)]); title('Спектр: исправное состояние');
subplot(2,2,4);
plot(f2, a2); grid on; xlabel('Частота, Гц'); ylabel('Амплитуда');
xlim([0 min(fs/2, 5000)]); title('Спектр: введённый дефект');
end

function [f, a] = one_sided_spectrum(x, fs)
x = x(:) - mean(x(:));
n = numel(x);
X = fft(x);
nHalf = floor(n/2) + 1;
a = abs(X(1:nHalf)) / n;
if nHalf > 2
    a(2:end-1) = 2*a(2:end-1);
end
f = (0:nHalf-1)' * fs/n;
end
