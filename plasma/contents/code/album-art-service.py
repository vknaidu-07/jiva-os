#!/usr/bin/env python3
"""Resolve Spotify's MPRIS artwork to a local image for the lock screen."""

from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPException
import os
from pathlib import Path
import re
from tempfile import TemporaryDirectory
from urllib.error import URLError
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener


SERVICE = 'org.jiva.AlbumArt1'
OBJECT_PATH = '/AlbumArt'
API = f'''<node><interface name="{SERVICE}">
    <method name="Resolve"><arg type="s" direction="in"/><arg type="s" direction="out"/></method>
</interface></node>'''
MAX_IMAGE_SIZE = 2 * 1024 * 1024
SPOTIFY_ART = re.compile(r'https://(?:i\.scdn\.co|open\.spotify\.com)/image/([a-f0-9]{40})\Z')
MIME_TYPES = {'image/jpeg': ('.jpg', b'\xff\xd8\xff'),
              'image/png': ('.png', b'\x89PNG\r\n\x1a\n')}


class RejectRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def spotify_art_id(value):
    match = SPOTIFY_ART.fullmatch(value)
    return match[1] if match else ''


def download_image(art_id):
    request = Request(f'https://i.scdn.co/image/{art_id}', headers={'Accept': 'image/jpeg, image/png'})
    try:
        with build_opener(ProxyHandler({}), RejectRedirects()).open(request, timeout=6) as response:
            image_type = MIME_TYPES.get(response.headers.get_content_type())
            if not image_type:
                return None
            extension, magic = image_type
            image = response.read(MAX_IMAGE_SIZE + 1)
            if len(image) > MAX_IMAGE_SIZE or not image.startswith(magic):
                return None
            return extension, image
    except (OSError, URLError, HTTPException):
        return None


class AlbumArt:
    def __init__(self, directory, executor, schedule):
        self.directory = directory
        self.executor = executor
        self.schedule = schedule
        self.pending = {}
        self.cache = OrderedDict()

    def resolve(self, url, reply):
        art_id = spotify_art_id(url)
        if not art_id:
            reply('')
            return
        cached = self.cache.get(art_id)
        if cached and cached.is_file():
            self.cache.move_to_end(art_id)
            reply(cached.as_uri())
            return
        if art_id in self.pending:
            requests = self.pending[art_id]
            if len(requests) < 8:
                requests.append(reply)
            else:
                reply('')
            return
        if len(self.pending) >= 3:
            reply('')
            return
        self.pending[art_id] = [reply]
        job = self.executor.submit(download_image, art_id)
        job.add_done_callback(lambda task: self.schedule(self.finish, art_id, task))

    def finish(self, art_id, task):
        requests = self.pending.pop(art_id)
        result = ''
        try:
            downloaded = task.result()
            if downloaded:
                extension, image = downloaded
                path = self.directory / f'{art_id}{extension}'
                path.write_bytes(image)
                self.cache[art_id] = path
                self.cache.move_to_end(art_id)
                if len(self.cache) > 8:
                    _, expired = self.cache.popitem(last=False)
                    expired.unlink(missing_ok=True)
                result = path.as_uri()
        except OSError:
            pass
        for reply in requests:
            reply(result)
        return False


def main():
    from gi.repository import Gio, GLib

    connection = Gio.bus_get_sync(Gio.BusType.SESSION)
    interface = Gio.DBusNodeInfo.new_for_xml(API).interfaces[0]
    loop = GLib.MainLoop()
    with (TemporaryDirectory(prefix='jiva-album-art-', dir=os.environ['XDG_RUNTIME_DIR']) as folder,
          ThreadPoolExecutor(max_workers=2, thread_name_prefix='jiva-album-art') as executor):
        service = AlbumArt(Path(folder), executor, GLib.idle_add)

        def handle_call(_connection, _sender, _path, _interface, _name, arguments, invocation):
            service.resolve(arguments.unpack()[0],
                            lambda path: invocation.return_value(GLib.Variant('(s)', (path,))))

        connection.register_object(OBJECT_PATH, interface, handle_call, None, None)
        owner = Gio.bus_own_name_on_connection(connection, SERVICE, Gio.BusNameOwnerFlags.NONE,
                                                None, lambda *_: loop.quit())
        try:
            loop.run()
        finally:
            Gio.bus_unown_name(owner)


if __name__ == '__main__':
    main()
