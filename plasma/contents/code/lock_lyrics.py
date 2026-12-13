#!/usr/bin/env python3
"""Import a local LRC lyric file for a matching Jiva lock-screen track."""

import argparse
import json
from pathlib import Path
import re
import subprocess


LINE_TIME = re.compile(r'\[(\d{1,4}):([0-5]\d)(?:[.:](\d{1,3}))?\]')
WORD_TIME = re.compile(r'<(\d{1,4}):([0-5]\d)(?:[.:](\d{1,3}))?>')
CONFIG = ('--file', 'kscreenlockerrc', '--group', 'Greeter', '--group', 'LnF', '--key', 'jivaLyricCatalog')
MAX_CATALOG = 96_000


def milliseconds(timestamp):
    minutes, seconds, fraction = timestamp.groups()
    return (int(minutes) * 60 + int(seconds)) * 1000 + int((fraction or '').ljust(3, '0'))


def read_cues(text):
    cues = {}
    for line in text.splitlines():
        line = line.strip()
        line_stamps = []
        while (stamp := LINE_TIME.match(line)) is not None:
            line_stamps.append(milliseconds(stamp))
            line = line[stamp.end():]
        if not line_stamps:
            continue

        line = line.strip()
        words = list(WORD_TIME.finditer(line))
        if not words:
            if line:
                for start in line_stamps:
                    cues[start] = line[:200]
            continue

        # Keep the text between tags verbatim so split syllables and punctuation join correctly.
        fragments = [(0, line[:words[0].start()])]
        for index, word in enumerate(words):
            end = words[index + 1].start() if index + 1 < len(words) else len(line)
            fragments.append((max(0, milliseconds(word) - line_stamps[0]), line[word.end():end]))

        fragments = [(delay, part) for delay, part in fragments if part]
        if not fragments:
            continue
        fragments[0] = (fragments[0][0], fragments[0][1].lstrip())
        fragments[-1] = (fragments[-1][0], fragments[-1][1].rstrip())

        segments = []
        remaining = 200
        for delay, part in fragments:
            part = part[:remaining]
            if not part:
                continue
            remaining -= len(part)
            if segments and delay <= segments[-1][0]:
                segments[-1][1] += part
            else:
                segments.append([delay, part])

        if segments:
            for start in line_stamps:
                cues[start] = segments
    return sorted(cues.items())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('lyrics', type=Path)
    parser.add_argument('--title', required=True)
    parser.add_argument('--artist', required=True)
    args = parser.parse_args()
    title, artist = args.title.strip(), args.artist.strip()
    if not title or not artist:
        parser.error('Enter the title and artist as shown in the media player.')
    if args.lyrics.stat().st_size > MAX_CATALOG:
        parser.error('The lyric file exceeds 96 kB.')
    cues = read_cues(args.lyrics.read_text(encoding='utf-8-sig'))
    if not cues:
        parser.error('The lyric file has no timed lines or words.')

    stored = subprocess.check_output(['kreadconfig6', *CONFIG, '--default', '[]'], text=True)
    try:
        catalog = json.loads(stored)
        if not isinstance(catalog, list):
            raise ValueError('catalog is not a list')
    except ValueError as exc:
        parser.error(f'The saved lyric catalog could not be read: {exc}')

    key = (title.lower(), artist.lower())
    catalog = [track for track in catalog if not isinstance(track, dict) or
               (str(track.get('title', '')).strip().lower(), str(track.get('artist', '')).strip().lower()) != key]
    catalog.append({'title': title, 'artist': artist, 'cues': cues})
    serialized = json.dumps(catalog, ensure_ascii=False, separators=(',', ':'))
    if len(serialized.encode('utf-8')) > MAX_CATALOG:
        parser.error('The lock-screen lyric catalog exceeds 96 kB.')
    subprocess.run(['kwriteconfig6', *CONFIG, serialized], check=True)
    print(f'Imported {len(cues)} timed lyric lines for {title} by {artist}.')


if __name__ == '__main__':
    main()
