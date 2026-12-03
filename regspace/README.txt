Регистровое пространство CORDIC, Avalon-MM
=========================================

Шина данных имеет ширину 32 бита. Порт i_address принимает адреса слов.
Байтовое смещение относительно базового адреса равно адресу слова × 4.
Разрешения байтов при записи задаёт i_byteenable.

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
15:0 содержат знаковый угол Q2.14 в единицах π. Для загрузки одного
слова запишите данные по адресу 0x12, затем запишите 2 в MEMORY_CONTROL.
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

Описание cordic_regs.rdl используется для генерации code/cordic_regs.sv
с помощью PeakRDL. Quartus и ModelSim подключают этот файл из code.

Сборка и симуляция
------------------

Проект Quartus находится в DE2_115_Lab_Cordic/DE2_115_Lab_Cordic.qpf.
В консоли ModelSim перейдите в Lab_Cordic/run и выполните:

  do start.do

Тестбенч Avalon-MM подаёт данные из code/memfile.dat
и выводит результаты в Transcript.
