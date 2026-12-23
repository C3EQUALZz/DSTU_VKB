"""Выбор Local Windows debugger для открытой в IDA базы Lab4.exe."""

from pathlib import Path

import ida_dbg
import ida_nalt


def configure_lab4():
    folder = Path(r"C:\Lab4")
    target = folder / "Lab4.exe"
    if not target.is_file() or Path(ida_nalt.get_input_file_path()) != target:
        raise RuntimeError(f"Сначала откройте в IDA файл {target}")
    if ida_dbg.is_debugger_on():
        raise RuntimeError("Завершите текущий сеанс отладки перед настройкой.")

    if not ida_dbg.load_debugger("win32", False):
        raise RuntimeError("Не удалось выбрать Local Windows debugger.")
    ida_dbg.set_process_options(str(target), "", str(folder), "", "", -1)
    application, parameters, directory, host, _, _ = ida_dbg.get_process_options()
    if (Path(application) != target or parameters or Path(directory) != folder or host):
        raise RuntimeError("Проверьте пути в Debugger → Process options.")
    print(f"Local Windows debugger | {application} | {directory}")


if __name__ == "__main__":
    configure_lab4()
