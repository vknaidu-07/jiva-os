#!/usr/bin/env python3
"""Expose private quote-sheet actions to Jiva over the session bus."""

import json
import signal
from threading import Event, Thread
from time import monotonic, time

import gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib

from google_quote_sheet import PrivateState, QuoteError, QuoteSheet, Reauthorize, codes_from_json


SERVICE = 'org.jiva.GoogleQuotes1'
OBJECT = '/Watchlist'


class QuoteService:
    def __init__(self):
        self.sheet = QuoteSheet(PrivateState())
        self.last_call = monotonic()
        self.busy = ''
        self.error = ''
        self.last_checked = 0
        self.quotes = {}
        self.authorized = bool(self.sheet.account.get('refresh_token'))
        self.cancelled = Event()

    def snapshot(self):
        identifier = self.sheet.sheet_id
        return {
            'client': bool(self.sheet.client),
            'connected': self.authorized,
            'busy': self.busy,
            'error': self.error,
            'sheet': f'https://docs.google.com/spreadsheets/d/{identifier}/edit' if identifier else '',
            'quotes': self.quotes,
            'checked': self.last_checked,
        }

    def complete(self, mode, quotes, error, reauthorize):
        self.busy = ''
        self.error = error
        if reauthorize:
            self.authorized = False
        elif self.sheet.account.get('refresh_token') and (mode == 'signingIn' or not error):
            self.authorized = True
        if quotes is not None:
            self.quotes = quotes
            self.last_checked = round(time() * 1000)
        return GLib.SOURCE_REMOVE

    def start(self, mode, action):
        if self.busy:
            return
        self.busy = mode
        self.error = ''

        def run():
            quotes = None
            message = ''
            reauthorize = False
            try:
                quotes = action()
            except QuoteError as error:
                message = str(error)
                reauthorize = isinstance(error, Reauthorize)
            except (OSError, TypeError, ValueError):
                message = 'Jiva could not read its private Google settings.'
            GLib.idle_add(self.complete, mode, quotes, message, reauthorize)

        Thread(target=run, name=mode, daemon=True).start()

    def sign_in(self, codes):
        self.sheet.sign_in(self.cancelled)
        return self.sheet.sync(codes) if codes else None

    def call(self, connection, sender, path, interface, method, parameters, invocation):
        self.last_call = monotonic()
        args = parameters.unpack()
        try:
            if method == 'ImportClient':
                self.start('importing', lambda: self.sheet.import_client(args[0]))
            elif method == 'Connect' and not self.busy:
                codes = codes_from_json(args[0])
                self.cancelled.clear()
                self.start('signingIn', lambda: self.sign_in(codes))
            elif method == 'Refresh' and self.authorized and not self.busy:
                codes = codes_from_json(args[0])
                if self.sheet.sheet_id or codes:
                    self.start('refreshing', lambda: self.sheet.sync(codes))
            elif method == 'Cancel' and self.busy == 'signingIn':
                self.cancelled.set()
            elif method == 'Disconnect' and not self.busy:
                self.sheet.disconnect()
                self.authorized = False
                self.last_checked = 0
                self.quotes = {}
                self.error = ''
        except QuoteError as error:
            self.error = str(error)
        except OSError:
            self.error = 'Jiva could not update its private Google settings.'
        invocation.return_value(GLib.Variant('(s)', (json.dumps(self.snapshot(), separators=(',', ':')),)))


def main():
    methods = {'Status': '', 'ImportClient': 's', 'Connect': 's', 'Refresh': 's',
               'Cancel': '', 'Disconnect': ''}
    xml = f'<node><interface name="{SERVICE}">'
    for name, signature in methods.items():
        xml += f'<method name="{name}">'
        if signature:
            xml += f'<arg name="input" type="{signature}" direction="in"/>'
        xml += '<arg name="state" type="s" direction="out"/></method>'
    interface = Gio.DBusNodeInfo.new_for_xml(xml + '</interface></node>').interfaces[0]
    try:
        service = QuoteService()
    except (QuoteError, OSError, TypeError, ValueError):
        raise SystemExit('Jiva could not open its private Google settings.') from None
    loop = GLib.MainLoop()

    def register(bus, _name):
        bus.register_object(OBJECT, interface, service.call, None, None)

    def expire():
        if not service.busy and monotonic() - service.last_call > 90:
            loop.quit()
            return GLib.SOURCE_REMOVE
        return GLib.SOURCE_CONTINUE

    name = Gio.bus_own_name(Gio.BusType.SESSION, SERVICE, Gio.BusNameOwnerFlags.NONE,
                            register, None, lambda *_: loop.quit())
    GLib.timeout_add_seconds(10, expire)
    GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, loop.quit)
    try:
        loop.run()
    finally:
        service.cancelled.set()
        Gio.bus_unown_name(name)


if __name__ == '__main__':
    main()
