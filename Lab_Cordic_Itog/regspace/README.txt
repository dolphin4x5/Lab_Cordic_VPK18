Регистровое пространство CORDIC, Avalon-MM
=========================================

Шина данных имеет ширину 32 бита. 16-битный порт i_avalon_address
принимает адреса слов.
Байтовое смещение относительно базового адреса равно адресу слова × 4.
Разрешения байтов при записи задаёт i_avalon_byteenable.
Аппаратный i_rst активен по единице и действует асинхронно.
Команда сброса из CONTROL применяется синхронно на фронте i_clk.

Слово  Байты  Биты  Доступ  Регистр
0x00   0x00    32   R       VERSION
0x04   0x10     2   RW      CONTROL
0x08   0x20     3   R       STATUS
0x12   0x48    17   RW      INPUT_MEMORY_DATA
0x16   0x58     2   RW      MEMORY_CONTROL
0x20   0x80    16   R       OUTPUT_MEMORY_DATA
0x24   0x90     5   RW      NUM_ITERATIONS
0x28   0xA0     4   RW      ERROR_FLAGS

CONTROL — запись 1 запускает расчёт загруженных слов, запись 2 сбрасывает
блок. STATUS принимает значения 4 (готов), 2 (считает), 1 (завершено).

В INPUT_MEMORY_DATA бит 16 выбирает синус (0) или косинус (1). Биты
15:0 содержат знаковый угол Q2.14 в единицах π. Углы, отличающиеся
на полный оборот, дают одинаковый результат. Для загрузки одного слова
запишите данные по адресу 0x12, затем запишите 2 в MEMORY_CONTROL.
Глубина входной RAM по умолчанию составляет 24 слова.

После STATUS=1 запишите 1 в MEMORY_CONTROL, затем прочитайте результат
Q2.14 из битов 15:0 регистра OUTPUT_MEMORY_DATA. Повторное чтение этого
регистра возвращает сохранённое слово. Для следующего слова снова
запишите 1 в MEMORY_CONTROL.

NUM_ITERATIONS принимает значения от 4 до 16. Значение по умолчанию — 16.
ERROR_FLAGS содержит INVALID_COMMAND (бит 0), INVALID_STATE (бит 1),
BAD_ITERATIONS (бит 2) и INPUT_FULL (бит 3). Запись единицы очищает
соответствующий флаг.

Генерация RTL
-------------

Выполните из папки regspace:

  python -m pip install -r requirements.txt
  python generate.py

В cordic_regfile.rdl заданы поля и права доступа. В cordic_addrmap.rdl
регистровый файл подключается к адресной карте. PeakRDL генерирует
code/cordic_regs.sv с модулем cordic_regs и интерфейсом Avalon-MM,
code/reg_pkg.sv с типами аппаратного интерфейса и справку regspace/html.
Для просмотра из папки regspace выполните:

  python -m http.server 8000 --bind 127.0.0.1 --directory html

Откройте http://127.0.0.1:8000/?p=cordic_regs.csr.

Верхний модуль cordic_lab3_top подключает порты i_avalon_* и o_avalon_*
к экземпляру avalon_mm_intf. Файл code/wrapper.sv связывает этот
интерфейс со сгенерированным блоком и напрямую подключает поля hwif_in
и hwif_out. Верхний модуль регистрирует ответы Avalon-MM и формирует
invalid_command при сочетании START + RST_CORE или READ_WORD + WRITE_WORD.
При сборке avalon_mm_intf.sv и reg_pkg.sv идут перед cordic_regs.sv.

Сборка и симуляция
------------------

Отдельный проект ядра находится в quartus_core. Он использует исходники
из code и ограничение 100 МГц на i_clk. Команда из quartus_core:

  quartus_sh --flow compile cordic_pipeline

Проект Quartus для платы находится в DE2_115_Lab_Cordic. SOPC Builder
использует копии RTL в DE2_115_Lab_Cordic/code. После изменений исходников
из code обновите соответствующие копии перед сборкой проекта платы.
Внешние порты Avalon-MM и карта регистров сохранены.

Верхний модуль подключает входную RAM из cordic_ram.sv, FIFO, конвейер и
cordic_control. Чтение RAM синхронное, сброса у массива данных нет.
Автомат и счётчики находятся в cordic_control.sv, а арифметика одной
стадии — в cordic_iteration.sv.

В консоли ModelSim перейдите в Lab_Cordic_Itog/run и выполните:

  do start.do

Тестбенч Avalon-MM подаёт данные из code/memfile.dat
и выводит результаты в Transcript.

Для проверки отдельного ядра создайте эталонные векторы командой
python cordic_reference.py из папки run и выполните в ModelSim do core.do.
Тест проверяет 88 отсчётов, выдержку между valid и результатом, пропуски
тактов и отмену отсчёта по сбросу. Он сохраняет диаграмму cordic_core.vcd.
Редактируемые схемы для diagrams.net находятся в schemes.
