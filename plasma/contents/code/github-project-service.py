#!/usr/bin/env python3
"""Expose read-only GitHub project progress to Jiva's Plasma session."""

import json
import os
from pathlib import Path
import signal
from threading import Thread
from time import monotonic, time

import gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib

from github_projects import TOKEN, ProjectError, RateLimited, Unavailable, fetch_progress, source_list


SERVICE = 'org.jiva.GitHubProjects1'
OBJECT = '/Projects'


class Wallet:
    def __init__(self):
        parent = Path(os.environ.get('XDG_STATE_HOME') or Path.home() / '.local/state')
        self.marker = parent / 'jiva/github-wallet-configured'
        self.attributes = {'service': 'github.com'}

    @property
    def configured(self):
        return self.marker.is_file()

    def secret_schema(self):
        try:
            gi.require_version('Secret', '1')
            from gi.repository import Secret
        except (ValueError, ImportError):
            raise ProjectError('Linux Secret Service is required to store a GitHub token.') from None
        # Plasma may advertise KDE's name for the daemon before it owns the public name.
        try:
            bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
            args = ('org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus')
            owner = bus.call_sync(*args, 'NameHasOwner', GLib.Variant('(s)', ('org.freedesktop.secrets',)),
                                  None, Gio.DBusCallFlags.NONE, 2000, None).unpack()[0]
            available = bus.call_sync(*args, 'ListActivatableNames', None, None,
                                      Gio.DBusCallFlags.NONE, 2000, None).unpack()[0] if not owner else []
            if 'org.kde.secretservicecompat' in available and 'org.freedesktop.secrets' not in available:
                bus.call_sync(*args, 'StartServiceByName', GLib.Variant('(su)', ('org.kde.secretservicecompat', 0)),
                              None, Gio.DBusCallFlags.NONE, 4000, None)
        except GLib.Error:
            pass
        schema = Secret.Schema.new('org.jiva.GitHubProjects', Secret.SchemaFlags.NONE,
                                   {'service': Secret.SchemaAttributeType.STRING})
        return Secret, schema

    def store(self, token):
        api, schema = self.secret_schema()
        try:
            stored = api.password_store_sync(schema, self.attributes, api.COLLECTION_DEFAULT,
                                             'Jiva GitHub projects', token, None)
        except GLib.Error:
            raise ProjectError('Jiva could not save the token. Open or unlock your Linux wallet.') from None
        if not stored:
            raise ProjectError('Your wallet did not save the GitHub token.')
        self.marker.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        self.marker.touch(mode=0o600)

    def load(self):
        if not self.configured:
            return ''
        api, schema = self.secret_schema()
        try:
            token = api.password_lookup_sync(schema, self.attributes, None)
        except GLib.Error:
            raise ProjectError('Unlock your Linux wallet to refresh private repos.') from None
        if not token:
            raise ProjectError('Your saved GitHub token is missing. Add it again in GitHub access.')
        return token

    def clear(self):
        api, schema = self.secret_schema()
        try:
            api.password_clear_sync(schema, self.attributes, None)
        except GLib.Error:
            raise ProjectError('Jiva could not remove the token. Unlock your Linux wallet and try again.') from None
        self.marker.unlink(missing_ok=True)


class Projects:
    def __init__(self):
        self.wallet = Wallet()
        self.session_token = ''
        self.last_call = monotonic()
        self.busy = ''
        self.error = ''
        self.progress = {}
        self.resume = 0

    def state(self):
        return {'tokenSaved': self.wallet.configured, 'sessionToken': bool(self.session_token),
                'busy': self.busy, 'error': self.error,
                'progress': self.progress, 'retryAfter': round(self.resume * 1000)}

    def refresh(self, sources):
        records = {}
        error = ''
        try:
            token = self.session_token or self.wallet.load()
        except ProjectError as failure:
            token = ''
            error = str(failure)
        retry = 0
        reason = ''
        if self.resume > time():
            retry = self.resume
            reason = 'GitHub is limiting requests. Jiva will retry later.'
        for source in sources:
            if not reason:
                try:
                    records[source] = {**fetch_progress(source, token), 'checked': round(time() * 1000)}
                    continue
                except RateLimited as failure:
                    retry = failure.resume
                    reason = str(failure)
                except Unavailable as failure:
                    reason = str(failure)
                except ProjectError as failure:
                    records[source] = {**self.progress.get(source, {}), 'error': str(failure)}
                    continue
            records[source] = {**self.progress.get(source, {}), 'error': reason}
        return records, error, retry

    def change_token(self, token):
        if token is None:
            self.wallet.clear()
        else:
            self.wallet.store(token)
        return {}, '', 0

    def use_session_token(self, token):
        self.session_token = token
        self.progress = {}
        self.error = ''
        self.resume = 0

    def finish(self, records, error, retry):
        self.busy = ''
        self.error = error
        if records is not None:
            self.progress = records
            self.resume = retry
        return GLib.SOURCE_REMOVE

    def run(self, phase, operation):
        self.busy = phase
        self.error = ''

        def worker():
            try:
                outcome = operation()
            except ProjectError as error:
                outcome = None, str(error), 0
            except (OSError, TypeError, ValueError):
                outcome = None, 'Jiva could not complete the GitHub request.', 0
            GLib.idle_add(self.finish, *outcome)

        Thread(target=worker, name=phase, daemon=True).start()

    def call(self, connection, sender, path, interface, method, parameters, invocation):
        self.last_call = monotonic()
        args = parameters.unpack()
        if not self.busy:
            try:
                if method == 'Refresh':
                    sources = source_list(args[0])
                    self.run('checking', lambda: self.refresh(sources))
                elif method in ('StoreToken', 'UseSessionToken'):
                    token = args[0].strip()
                    if not TOKEN.fullmatch(token):
                        raise ProjectError('Enter a GitHub personal access token.')
                    if self.session_token or (method == 'UseSessionToken' and self.wallet.configured):
                        raise ProjectError('Remove the active token before switching how it is stored.')
                    if method == 'UseSessionToken':
                        self.use_session_token(token)
                    else:
                        self.run('saving', lambda: self.change_token(token))
                elif method == 'RemoveToken':
                    if self.session_token:
                        self.use_session_token('')
                    elif self.wallet.configured:
                        self.run('removing', lambda: self.change_token(None))
            except ProjectError as error:
                self.error = str(error)
        invocation.return_value(GLib.Variant('(s)', (json.dumps(self.state(), separators=(',', ':')),)))


def main():
    methods = {'Status': '', 'Refresh': 's', 'StoreToken': 's', 'UseSessionToken': 's', 'RemoveToken': ''}
    xml = f'<node><interface name="{SERVICE}">'
    for name, signature in methods.items():
        xml += f'<method name="{name}">'
        if signature:
            xml += f'<arg name="input" type="{signature}" direction="in"/>'
        xml += '<arg name="state" type="s" direction="out"/></method>'
    interface = Gio.DBusNodeInfo.new_for_xml(xml + '</interface></node>').interfaces[0]
    service = Projects()
    loop = GLib.MainLoop()

    def register(bus, _name):
        bus.register_object(OBJECT, interface, service.call, None, None)

    def expire():
        if not service.busy and not service.session_token and monotonic() - service.last_call > 150:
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
        Gio.bus_unown_name(name)


if __name__ == '__main__':
    main()
