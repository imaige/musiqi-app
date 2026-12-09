"""Refresh assets/yt from the newest yt-dlp + yt-dlp-ejs (PyPI).

- core.min.js / lib.min.js: yt-dlp EJS challenge solver scripts
- config.json: TVHTML5 (Samsung) client constants from yt-dlp's
  INNERTUBE_CLIENTS['tv_samsung']

Bumps "rev" only when something changed, so installed apps download the
new files from GitHub Pages on their next start.

Run: pip install -U yt-dlp yt-dlp-ejs && python tool/update_yt_assets.py
"""
import json
import pathlib
import sys

import yt_dlp.version
import yt_dlp_ejs
from yt_dlp.extractor.youtube._base import INNERTUBE_CLIENTS

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'yt'


def main() -> int:
    solver = pathlib.Path(yt_dlp_ejs.__file__).parent / 'yt' / 'solver'
    lib = (solver / 'lib.min.js').read_text(encoding='utf-8')
    core = (solver / 'core.min.js').read_text(encoding='utf-8')
    client = INNERTUBE_CLIENTS['tv_samsung']['INNERTUBE_CONTEXT']['client']
    tv = {
        'clientVersion': client['clientVersion'],
        'deviceModel': client['deviceModel'],
        'userAgent': client['userAgent'],
    }

    cfg_path = OUT / 'config.json'
    old = json.loads(cfg_path.read_text(encoding='utf-8'))
    changed = (
        old.get('tv') != tv
        or (OUT / 'lib.min.js').read_text(encoding='utf-8') != lib
        or (OUT / 'core.min.js').read_text(encoding='utf-8') != core
    )
    if not changed:
        print('assets/yt up to date')
        return 0

    (OUT / 'lib.min.js').write_text(lib, encoding='utf-8', newline='\n')
    (OUT / 'core.min.js').write_text(core, encoding='utf-8', newline='\n')
    new = {
        'rev': int(old.get('rev', 0)) + 1,
        'ejsVersion': yt_dlp_ejs.version,
        'ytDlpVersion': yt_dlp.version.__version__,
        'tv': tv,
    }
    cfg_path.write_text(json.dumps(new, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(f'assets/yt updated to rev {new["rev"]} (yt-dlp {new["ytDlpVersion"]}, ejs {new["ejsVersion"]})')
    return 0


if __name__ == '__main__':
    sys.exit(main())
