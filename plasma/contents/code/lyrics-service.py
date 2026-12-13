#!/usr/bin/env python3
"""Look up timed lyrics for the lock screen after the user enables online lookup."""

from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPException
import json
import re
import subprocess
from time import monotonic
from unicodedata import normalize
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener

from lock_lyrics import MAX_CATALOG, read_cues


SERVICE = 'org.jiva.Lyrics1'
PATH = '/Lyrics'
API = f'''<node><interface name="{SERVICE}">
    <method name="GetContact"><arg type="s" direction="out"/></method>
    <method name="SetContact"><arg type="s" direction="in"/><arg type="b" direction="out"/></method>
    <method name="Find">
        <arg type="s" direction="in"/><arg type="s" direction="in"/>
        <arg type="s" direction="in"/><arg type="u" direction="in"/>
        <arg type="s" direction="out"/>
    </method>
</interface></node>'''
CONFIG = ('--file', 'jiva-lyricsrc', '--group', 'Lookup', '--key', 'ProjectContact')
MAX_RESPONSE = 384 * 1024
EMAIL = re.compile(r'[A-Za-z0-9][A-Za-z0-9._+%-]*@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+\Z')
VISIBLE_ASCII = re.compile(r'[\x21-\x7e]{1,220}\Z')


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def valid_contact(value):
    if not VISIBLE_ASCII.fullmatch(value) or any(char in value for char in '()\\'):
        return False
    if EMAIL.fullmatch(value):
        return True
    try:
        url = urlsplit(value)
        return bool(url.scheme == 'https' and url.hostname and '.' in url.hostname and
                    '@' not in url.netloc and not url.query and not url.fragment)
    except ValueError:
        return False


def saved_contact():
    try:
        value = subprocess.check_output(['kreadconfig6', *CONFIG], text=True, timeout=3).strip()
    except (OSError, subprocess.SubprocessError):
        return ''
    return value if valid_contact(value) else ''


def matching_text(value):
    return ' '.join(normalize('NFC', value).casefold().split()) if isinstance(value, str) else ''


def decoded_lyrics(data, title, artist, album, duration):
    if not isinstance(data, dict) or data.get('instrumental') is True:
        return '[]'
    if (matching_text(data.get('trackName')) != matching_text(title) or
            matching_text(data.get('artistName')) != matching_text(artist) or
            (album and matching_text(data.get('albumName')) != matching_text(album))):
        return '[]'
    length = data.get('duration')
    if type(length) not in (int, float) or not 1 <= length <= 3602 or abs(length - duration) > 2:
        return '[]'
    lyrics = data.get('syncedLyrics')
    if not isinstance(lyrics, str) or len(lyrics.encode('utf-8', errors='replace')) > MAX_CATALOG:
        return '[]'
    cues = [(stamp, words) for stamp, words in read_cues(lyrics) if stamp <= (duration + 2) * 1000]
    result = json.dumps(cues, ensure_ascii=True, separators=(',', ':'))
    return result if len(result) <= MAX_CATALOG else '[]'


def lookup(track, contact):
    title, artist, album, duration = track
    query = {'track_name': title, 'artist_name': artist, 'duration': duration}
    if album:
        query['album_name'] = album
    request = Request('https://lrclib.net/api/get?' + urlencode(query), headers={
        'Accept': 'application/json', 'User-Agent': f'Jiva/0.20 ({contact})',
    })
    try:
        with build_opener(ProxyHandler({}), NoRedirects()).open(request, timeout=6) as response:
            if response.headers.get_content_type() != 'application/json':
                return None, 0
            content = response.read(MAX_RESPONSE + 1)
            if len(content) > MAX_RESPONSE:
                return None, 0
            return decoded_lyrics(json.loads(content), *track), 0
    except HTTPError as exc:
        if exc.code == 404:
            return '[]', 0
        if exc.code == 429:
            wait = exc.headers.get('Retry-After', '')
            return None, min(120, max(10, int(wait))) if wait.isdecimal() and len(wait) < 5 else 60
    except (OSError, URLError, HTTPException, ValueError, RecursionError):
        pass
    return None, 0


class Lyrics:
    def __init__(self, contact, executor, schedule):
        self.contact = contact
        self.executor = executor
        self.schedule = schedule
        self.cache = OrderedDict()
        self.pending = {}
        self.generation = 0
        self.next_request = 0.0

    def set_contact(self, value):
        value = value.strip()
        if value and not valid_contact(value):
            return False
        try:
            subprocess.run(['kwriteconfig6', *CONFIG, value or '--delete'], check=True, timeout=3)
        except (OSError, subprocess.SubprocessError):
            return False
        if value != self.contact:
            self.contact = value
            self.generation += 1
            self.cache.clear()
        return True

    def find(self, title, artist, album, duration, reply):
        track = (title.strip(), artist.strip(), album.strip(), duration)
        if (not self.contact or not track[0] or not track[1] or not 1 <= duration <= 3600 or
                any(len(part.encode('utf-8')) > 512 for part in track[:3])):
            reply('[]')
            return
        now = monotonic()
        cached = self.cache.get(track)
        if cached and now < cached[0]:
            self.cache.move_to_end(track)
            reply(cached[1])
            return
        key = (self.generation, track)
        if key in self.pending and len(self.pending[key]) < 8:
            self.pending[key].append(reply)
            return
        if len(self.pending) >= 2 or key in self.pending or now < self.next_request:
            reply('[]')
            return
        self.pending[key] = [reply]
        self.next_request = now + 1
        task = self.executor.submit(lookup, track, self.contact)
        task.add_done_callback(lambda completed: self.schedule(self.finish, key, completed))

    def finish(self, key, task):
        callbacks = self.pending.pop(key)
        generation, track = key
        result, wait = task.result()
        now = monotonic()
        self.next_request = max(self.next_request, now + wait)
        if generation != self.generation:
            result = None
        if result is not None:
            self.cache[track] = (now + (180 if result == '[]' else 1200), result)
            self.cache.move_to_end(track)
            if len(self.cache) > 16:
                self.cache.popitem(last=False)
        for reply in callbacks:
            reply(result or '[]')
        return False


def main():
    from gi.repository import Gio, GLib

    connection = Gio.bus_get_sync(Gio.BusType.SESSION)
    interface = Gio.DBusNodeInfo.new_for_xml(API).interfaces[0]
    loop = GLib.MainLoop()
    with ThreadPoolExecutor(max_workers=2, thread_name_prefix='jiva-lyrics') as executor:
        service = Lyrics(saved_contact(), executor, GLib.idle_add)

        def handle(_connection, _sender, _path, _interface, method, arguments, invocation):
            def lyrics_reply(value):
                invocation.return_value(GLib.Variant('(s)', (value,)))

            if method == 'GetContact':
                lyrics_reply(service.contact)
            elif method == 'SetContact':
                saved = service.set_contact(arguments.unpack()[0])
                invocation.return_value(GLib.Variant('(b)', (saved,)))
            elif method == 'Find':
                service.find(*arguments.unpack(), lyrics_reply)

        connection.register_object(PATH, interface, handle, None, None)
        owner = Gio.bus_own_name_on_connection(connection, SERVICE, Gio.BusNameOwnerFlags.NONE,
                                                None, lambda *_: loop.quit())
        try:
            loop.run()
        finally:
            Gio.bus_unown_name(owner)


if __name__ == '__main__':
    main()
