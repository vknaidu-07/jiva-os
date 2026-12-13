"""Store account tokens in the Linux desktop's Secret Service."""

import gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib


class WalletError(Exception):
    pass


class DesktopSecret:
    def __init__(self, schema, service, label):
        self.name = schema
        self.attributes = {'service': service}
        self.label = label

    def api(self):
        try:
            gi.require_version('Secret', '1')
            from gi.repository import Secret
        except (ValueError, ImportError):
            raise WalletError('Linux Secret Service is required to save this account.') from None
        # Plasma may advertise KDE's activation name before it owns the public Secret Service name.
        try:
            bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
            args = ('org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus')
            active = bus.call_sync(*args, 'NameHasOwner', GLib.Variant('(s)', ('org.freedesktop.secrets',)),
                                   None, Gio.DBusCallFlags.NONE, 2000, None).unpack()[0]
            names = bus.call_sync(*args, 'ListActivatableNames', None, None, Gio.DBusCallFlags.NONE,
                                  2000, None).unpack()[0] if not active else []
            if 'org.kde.secretservicecompat' in names and 'org.freedesktop.secrets' not in names:
                bus.call_sync(*args, 'StartServiceByName', GLib.Variant('(su)', ('org.kde.secretservicecompat', 0)),
                              None, Gio.DBusCallFlags.NONE, 4000, None)
        except GLib.Error:
            pass
        schema = Secret.Schema.new(self.name, Secret.SchemaFlags.NONE,
                                   {'service': Secret.SchemaAttributeType.STRING})
        return Secret, schema

    def store(self, token):
        api, schema = self.api()
        try:
            stored = api.password_store_sync(schema, self.attributes, api.COLLECTION_DEFAULT,
                                             self.label, token, None)
        except GLib.Error:
            raise WalletError('Could not save this account. Open or unlock your Linux wallet.') from None
        if not stored:
            raise WalletError('Your Linux wallet did not save the account.')

    def load(self):
        api, schema = self.api()
        try:
            return api.password_lookup_sync(schema, self.attributes, None) or ''
        except GLib.Error:
            raise WalletError('Unlock your Linux wallet to access this account.') from None

    def clear(self):
        api, schema = self.api()
        try:
            api.password_clear_sync(schema, self.attributes, None)
        except GLib.Error:
            raise WalletError('Could not remove this account. Unlock your Linux wallet and try again.') from None
