# Lab_Cordic_VPK18

CORDIC — комплекс лабораторных работ ВПК18.

## Структура

- `Lab_Cordic_Itog/code` — RTL, тестбенчи и входные данные.
- `Lab_Cordic_Itog/run` — сценарии ModelSim и эталонная программа Python.
- `Lab_Cordic_Itog/regspace` — SystemRDL, генератор и HTML-документация.
- `Lab_Cordic_Itog/schemes` — структурные схемы Draw.io.
- `Lab_Cordic_Itog/DE2_115_Lab_Cordic` — проект Quartus II 11.0 SP1 для DE2-115 и программа Nios II.
- `quartus_sv/cordic_core` — самостоятельная проверка вычислительного ядра.
- `quartus_sv/cordic_full` — самостоятельная проверка полного блока CORDIC.

## Запуск

Для проекта платы откройте `Lab_Cordic_Itog/DE2_115_Lab_Cordic/DE2_115_Lab_Cordic.qpf`.
Для проверки RTL откройте соответствующий QPF в `quartus_sv`.

Для моделирования ядра в каталоге `Lab_Cordic_Itog/run` выполните `python cordic_reference.py`, затем в ModelSim — `do core.do`. Для проверки блока Avalon-MM запустите `do start.do`. Оба сценария проверяют 24 исходных слова.

Регистровая документация открывается из `Lab_Cordic_Itog/regspace/html/index.html`.
