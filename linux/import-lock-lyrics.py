#!/usr/bin/env python3
"""Run the Jiva lyrics importer from the source archive."""

from pathlib import Path
from runpy import run_path


if __name__ == '__main__':
    project = Path(__file__).resolve().parent.parent
    run_path(str(project / 'plasma/contents/code/lock_lyrics.py'), run_name='__main__')
