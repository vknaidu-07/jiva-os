#!/usr/bin/env python3
"""Expose Jiva's Gmail inbox and explicit Google consent actions on the session bus."""

import json
import signal
from threading import Event, Thread
from time import monotonic, time

import gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib

from desktop_secret import DesktopSecret, WalletError
from gmail_inbox import GmailInbox
from google_quote_sheet import PrivateState, QuoteError, Reauthorize


SERVICE = 'org.jiva.Gmail1'
OBJECT = '/Inbox'


class InboxService:
    def __init__(self):
        wallet = DesktopSecret('org.jiva.Gmail', 'gmail.googleapis.com', 'Jiva Gmail inbox')
        self.inbox = GmailInbox(PrivateState('gmail'), wallet)
        self.last_call = monotonic()
        self.busy = ''
        self.error = ''
        self.reconnect = False
        self.preview_open = False
        self.data = {}
        self.cancelled = Event()

    def state(self):
        return {'client': bool(self.inbox.client), 'connected': self.inbox.connected,
                'saved': self.inbox.saved, 'busy': self.busy, 'error': self.error,
                'reconnect': self.reconnect, **self.data}

    def complete(self, operation, result, error, reconnect):
        self.busy = ''
        self.error = error
        self.reconnect = reconnect or (self.reconnect and bool(error))
        if self.reconnect or (operation == 'disconnecting' and not error):
            self.data = {}
        if result is not None:
            if not self.preview_open:
                result.pop('messages', None)
            self.data.update(result, checked=round(time() * 1000))
        return GLib.SOURCE_REMOVE

    def start(self, phase, action):
        self.busy = phase
        self.error = ''

        def worker():
            result = None
            error = ''
            reconnect = False
            try:
                result = action()
            except (QuoteError, WalletError) as problem:
                error = str(problem)
                reconnect = isinstance(problem, Reauthorize)
            except (OSError, TypeError, ValueError):
                error = 'Jiva could not update its private Gmail settings.'
            GLib.idle_add(self.complete, phase, result, error, reconnect)

        Thread(target=worker, name=phase, daemon=True).start()

    def call(self, connection, sender, path, interface, method, parameters, invocation):
        self.last_call = monotonic()
        args = parameters.unpack()
        if method == 'Cancel' and self.busy == 'signingIn':
            self.cancelled.set()
        elif method == 'ClosePreview':
            self.preview_open = False
            self.data.pop('messages', None)
        elif not self.busy:
            if method == 'ImportClient':
                self.start('importing', lambda: self.inbox.import_client(args[0]))
            elif method == 'UseWatchlistClient':
                self.start('importing', self.inbox.set_watchlist_client)
            elif method == 'Connect':
                self.cancelled.clear()
                self.start('signingIn', lambda: self.inbox.connect(self.cancelled, args[0]))
            elif method == 'Refresh' and self.inbox.connected and not self.reconnect:
                self.preview_open = args[0]
                if not self.preview_open:
                    self.data.pop('messages', None)
                self.start('refreshing', lambda: self.inbox.snapshot(args[0]))
            elif method == 'Disconnect':
                self.start('disconnecting', self.inbox.disconnect)
        invocation.return_value(GLib.Variant('(s)', (json.dumps(self.state(), separators=(',', ':')),)))


def main():
    methods = {'Status': '', 'ImportClient': 's', 'UseWatchlistClient': '', 'Connect': 'b',
               'Refresh': 'b', 'ClosePreview': '', 'Cancel': '', 'Disconnect': ''}
    xml = f'<node><interface name="{SERVICE}">'
    for name, signature in methods.items():
        xml += f'<method name="{name}">'
        if signature:
            xml += f'<arg name="input" type="{signature}" direction="in"/>'
        xml += '<arg name="state" type="s" direction="out"/></method>'
    interface = Gio.DBusNodeInfo.new_for_xml(xml + '</interface></node>').interfaces[0]
    try:
        service = InboxService()
    except (QuoteError, WalletError, OSError, TypeError, ValueError):
        raise SystemExit('Jiva could not open its private Gmail settings.') from None
    loop = GLib.MainLoop()

    def register(bus, _name):
        bus.register_object(OBJECT, interface, service.call, None, None)

    def expire():
        if not (service.busy or (service.inbox.connected and not service.inbox.saved)) and monotonic() - service.last_call > 150:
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
