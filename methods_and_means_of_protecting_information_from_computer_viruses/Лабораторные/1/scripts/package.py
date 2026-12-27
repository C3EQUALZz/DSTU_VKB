"""Assemble the KESL installation archive for import into Web Console."""
from pathlib import Path
from zipfile import ZipFile, ZIP_STORED

root = Path(__file__).resolve().parents[1]
folder = root / 'packages'
debs = sorted(folder.glob('kesl_*amd64.deb'))
with ZipFile(next(folder.glob('kesl-*.zip'))) as vendor, ZipFile(folder / 'KESL-lab.zip', 'w') as package:
    for entry in vendor.infolist():
        data = vendor.read(entry)
        if entry.filename == 'autoinstall.ini':
            data = data.replace(b'KERNEL_SRCS_INSTALL=Yes', b'KERNEL_SRCS_INSTALL=No')
            data = data.replace(b'UPDATE_EXECUTE=Yes', b'UPDATE_EXECUTE=No')
            assert b'USE_KSN=No' in data
        package.writestr(entry, data)
    for deb in debs: package.write(deb, deb.name, compress_type=ZIP_STORED)
print(package.filename)
