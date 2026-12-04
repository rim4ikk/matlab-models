%% Быстрая самопроверка расширения без запуска исходной Simulink-модели
% Запустите этот скрипт из папки расширения. Он создаёт небольшую
% искусственную технологическую выборку и проверяет генерацию признаков.

n = 240;
testTime = linspace(0, 10, n)';
testPmill = 1180 + 25*sin(2*pi*testTime/10);
testJT = 0.34 + 0.015*sin(2*pi*testTime/6);
testAlphaR = 0.465 + 0.01*sin(2*pi*testTime/8);
testData = table(testTime, testPmill, testJT, testAlphaR, ...
    'VariableNames', {'time','Pmill','JT','alpha_r'});

testOptions = struct('faultScenario','all','faultStartFraction',0.70, ...
    'currentWindow_s',0.5,'vibrationWindow_s',2,'acousticWindow_s',1, ...
    'randomSeed',17);
Dtest = generate_mill_diagnostics(testData, testOptions);
RCMtest = build_mill_rcm();

assert(height(Dtest.current) == n, 'Некорректная длина токового ряда.');
assert(height(Dtest.vibration) == n, 'Некорректная длина вибрационного ряда.');
assert(height(Dtest.acoustic) == n, 'Некорректная длина акустического ряда.');
assert(height(RCMtest) >= 1, 'RCM-таблица пуста.');
assert(all(isfinite(Dtest.current.IA_RMS_A)), 'В токовом ряду есть NaN/Inf.');
assert(all(isfinite(Dtest.vibration.V_RMS_g)), 'В вибрационном ряду есть NaN/Inf.');
assert(all(isfinite(Dtest.acoustic.A_level_dBFS)), 'В акустическом ряду есть NaN/Inf.');

disp('Самопроверка расширения пройдена.');
disp(RCMtest(:, {'ID','Asset','FailureMode','RPN','Priority'}));
