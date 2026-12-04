%% Расширенная диагностика модели SAG-мельницы
% ПОРЯДОК РАБОТЫ:
% 1. Откройте исходный проект ME-milling-circuit в MATLAB.
% 2. Запустите main.m. Он должен загрузить/сформировать переменные
%    tout, Pmill_out, JT_out (а также alpha_r_out, если они доступны).
% 3. Запустите этот скрипт из той же папки.
%
% Чтобы начать с нормального технологического режима, выберите в main.m
% режим fault-free (loadmode=3 или faultmode=3 при моделировании).
% Значения U_LL, cos(phi), КПД, обороты и частота дефекта подшипника ниже
% являются учебными настройками и требуют сверки с паспортом оборудования.

requiredVars = {'tout','Pmill_out','JT_out'};
for k = 1:numel(requiredVars)
    if ~exist(requiredVars{k}, 'var')
        error('Не найдена переменная %s. Сначала запустите исходный main.m.', requiredVars{k});
    end
end

if exist('alpha_r_out','var')
    alpha_r_data = alpha_r_out(:);
else
    warning('alpha_r_out не найдена: используется условное значение 0.465.');
    alpha_r_data = 0.465 * ones(numel(tout),1);
end

nData = numel(tout);
if numel(Pmill_out) ~= nData || numel(JT_out) ~= nData || numel(alpha_r_data) ~= nData
    error('Длины технологических рядов не совпадают. Проверьте исходные данные.');
end
processData = table(tout(:), Pmill_out(:), JT_out(:), alpha_r_data(:), ...
    'VariableNames', {'time','Pmill','JT','alpha_r'});

% Настройки расширенной диагностики.
diagnosticOptions = struct();
diagnosticOptions.motorVoltageLL_V = 6600; % пример: заменить по паспорту двигателя
diagnosticOptions.motorPowerFactor = 0.90; % уточнить по паспорту/измерениям
diagnosticOptions.motorEfficiency = 0.95;  % уточнить по паспорту/измерениям
diagnosticOptions.lineFrequency_Hz = 50;   % подтвердить для сети объекта
diagnosticOptions.shaftSpeed_rpm = 10;     % заменить фактической частотой вращения
diagnosticOptions.bearingDefectFrequency_Hz = 96; % рассчитать по геометрии подшипника
diagnosticOptions.currentSampleRate_Hz = 5000;
diagnosticOptions.currentWindow_s = 1;
diagnosticOptions.vibrationSampleRate_Hz = 12800;
diagnosticOptions.vibrationWindow_s = 10;
diagnosticOptions.acousticSampleRate_Hz = 16000;
diagnosticOptions.acousticWindow_s = 2;
diagnosticOptions.faultStartFraction = 0.70;
diagnosticOptions.faultScenario = 'all';
diagnosticOptions.randomSeed = 17;

D = generate_mill_diagnostics(processData, diagnosticOptions);
RCM = build_mill_rcm();

writetable(D.current, 'CurrentFeatures.csv');
writetable(D.vibration, 'VibrationFeatures.csv');
writetable(D.acoustic, 'AcousticFeatures.csv');
writetable(RCM, 'RCM_FailureModes.csv');
save('ExtendedDiagnostics.mat', 'D', 'RCM', 'processData', 'diagnosticOptions', '-v7.3');

plot_mill_diagnostics(D);

fprintf('\nРасширенная диагностика сформирована.\n');
fprintf('Начало введённого дефекта: %g (в единицах time исходной модели).\n', D.faultStartTime);
fprintf('Сценарий дефекта: %s.\n', D.faultScenario);
fprintf('Файлы: ExtendedDiagnostics.mat, CurrentFeatures.csv, VibrationFeatures.csv, AcousticFeatures.csv, RCM_FailureModes.csv.\n');
fprintf('ВНИМАНИЕ: высокочастотные токовые, вибрационные и акустические сигналы синтетические.\n');
