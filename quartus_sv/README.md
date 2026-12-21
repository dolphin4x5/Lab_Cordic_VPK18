# Проверка SystemVerilog в Quartus II 11.0 SP1

В этой папке две конфигурации для EP4CE115F29C7 (Cyclone IV E).

| Проект | Верхний уровень | Назначение |
|---|---|---|
| cordic_core/cordic_core.qpf | cordic_pipeline | ЛР2: проверка вычислительного ядра |
| cordic_full/cordic_full.qpf | cordic_lab3_top | ЛР4: проверка всего CORDIC, включая Avalon-MM, регистры, RAM, FIFO и управление |

Откройте нужный QPF в Quartus II 11.0 SP1 и выберите Processing → Start Compilation.
В состав проектов включены только синтезируемые SV-исходники из ../Lab_Cordic_Itog/code.
Оба проекта используют SDC с периодом i_clk 10 нс (100 МГц). Порты данных и
управления заданы виртуальными для оценки ресурсов и внутренней синхронизации.
Тактовый порт связан с PIN_Y2. Проекты предназначены для анализа RTL.

Для отчётов используйте Compilation Report, Tools → Netlist Viewers → RTL Viewer
и Technology Map Viewer, Tools → Chip Planner, а также TimeQuest Timing Analyzer.

Тестбенчи в синтез не включены. Для запуска ModelSim перейдите в каталог
../Lab_Cordic_Itog/run. Для ядра предварительно выполните
python cordic_reference.py, затем do core.do в Transcript.
Для полного блока выполните do start.do.

В проектах используются общие исходники по относительным путям, поэтому при
переносе сохраните расположение папок Lab_Cordic_Itog и quartus_sv.
