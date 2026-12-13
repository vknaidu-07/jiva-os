"""Read only the Gmail inbox details that Jiva displays."""

from email.header import decode_header, make_header
import json
import re
from time import monotonic
from unicodedata import category
from urllib.parse import urlencode

from google_quote_sheet import (TOKEN, PrivateState, QuoteError, authorize, checked_number,
                                parse_client, request_json, returned_token)


API = 'https://gmail.googleapis.com/gmail/v1/users/me'
SCOPE = 'https://www.googleapis.com/auth/gmail.metadata'
MESSAGE_ID = re.compile(r'[A-Za-z0-9_-]{1,128}\Z', re.ASCII)
ACCOUNT = re.compile(r'[^\s@]{1,128}@[^\s@]{1,128}\Z', re.ASCII)
INBOX_PAGE_SIZE = 10


def gmail(path, access_token, fields, *, query=(), allow_missing=False):
    parameters = urlencode([('fields', fields), *query])
    return request_json(f'{API}/{path}?{parameters}', access_token=access_token,
                        denied_message='Gmail declined access. Enable the Gmail API for your OAuth client and check its access.',
                        missing_message='Gmail could not open this inbox.', allow_missing=allow_missing)


def inbox_account(access_token):
    result = gmail('profile', access_token, 'emailAddress').get('emailAddress')
    if not isinstance(result, str) or not ACCOUNT.fullmatch(result) or not result.isascii() or not result.isprintable():
        raise QuoteError('Gmail did not return a usable account address.')
    return result


def unread_count(access_token):
    result = gmail('labels/INBOX', access_token, 'messagesUnread').get('messagesUnread')
    if type(result) is not int or not 0 <= result <= 2_147_483_647:
        raise QuoteError('Gmail could not return an unread count for this inbox.')
    return result


def display_header(value, maximum):
    if not isinstance(value, str):
        return ''
    value = value[:4096]
    try:
        value = str(make_header(decode_header(value)))
    except (LookupError, UnicodeError, ValueError):
        pass
    value = ''.join(' ' if char.isspace() else char for char in value if char.isspace() or category(char) not in ('Cc', 'Cf', 'Cs'))
    return ' '.join(value.split())[:maximum]


def recent_inbox(access_token):
    listing = gmail('messages', access_token, 'messages(id,threadId)',
                    query=(('maxResults', INBOX_PAGE_SIZE), ('labelIds', 'INBOX'))).get('messages', [])
    if not isinstance(listing, list):
        raise QuoteError('Gmail returned an unreadable inbox list.')
    messages = []
    threads = set()
    for entry in listing[:INBOX_PAGE_SIZE]:
        if not isinstance(entry, dict):
            continue
        identifier = entry.get('id', '')
        thread = entry.get('threadId', '')
        if not all(isinstance(value, str) and MESSAGE_ID.fullmatch(value) for value in (identifier, thread)) or thread in threads:
            continue
        data = gmail(f'messages/{identifier}', access_token, 'internalDate,labelIds,payload(headers(name,value))',
                     query=(('format', 'metadata'), ('metadataHeaders', 'From'), ('metadataHeaders', 'Subject')),
                     allow_missing=True)
        labels = data.get('labelIds')
        if not isinstance(labels, list) or 'INBOX' not in labels:
            continue
        payload = data.get('payload')
        headers = payload.get('headers', []) if isinstance(payload, dict) else []
        if not isinstance(headers, list):
            headers = []
        display = {}
        for header in headers:
            if isinstance(header, dict) and isinstance(header.get('name'), str):
                name = header['name'].lower()
                if name in ('from', 'subject') and name not in display:
                    display[name] = display_header(header.get('value'), 150 if name == 'from' else 220)
        stamp = data.get('internalDate', '')
        messages.append({'thread': thread, 'from': display.get('from') or 'Unknown sender',
                         'subject': display.get('subject') or '(No subject)', 'unread': 'UNREAD' in labels,
                         'timestamp': int(stamp) if isinstance(stamp, str) and re.fullmatch(r'[0-9]{1,13}', stamp) else 0})
        threads.add(thread)
    return sorted(messages, key=lambda message: message['timestamp'], reverse=True)


class GmailInbox:
    def __init__(self, settings, wallet):
        self.settings = settings
        self.wallet = wallet
        self.client = settings.read('client.json')
        self.saved = bool(settings.read('wallet.json').get('enabled'))
        self.refresh_token = ''
        self.access_token = ''
        self.expires = 0
        self.email = ''

    @property
    def connected(self):
        return self.saved or bool(self.refresh_token)

    def import_client(self, file_url):
        if self.connected:
            raise QuoteError('Disconnect Gmail before changing its OAuth client.')
        client = parse_client(file_url)
        self.settings.write('client.json', client)
        self.client = client

    def set_watchlist_client(self):
        if self.connected:
            raise QuoteError('Disconnect Gmail before changing its OAuth client.')
        client = PrivateState().read('client.json')
        if not client.get('client_id') or not client.get('client_secret'):
            raise QuoteError('Import a Google desktop OAuth file here or in Watchlist first.')
        self.settings.write('client.json', client)
        self.client = client

    def token_values(self, result):
        token = returned_token(result, 'access_token')
        ttl = checked_number(result.get('expires_in'))
        if not token or ttl is None or ttl < 30:
            raise QuoteError('Google returned an unusable Gmail token.')
        return token, monotonic() + ttl

    def save_refresh_token(self, refresh_token):
        self.wallet.store(json.dumps({'client_id': self.client['client_id'], 'refresh_token': refresh_token}))
        if self.saved:
            return
        try:
            self.settings.write('wallet.json', {'enabled': True})
        except OSError:
            self.wallet.clear()
            raise
        self.saved = True

    def connect(self, cancelled, keep):
        if not self.client:
            raise QuoteError('Import your Google desktop OAuth file first.')
        if self.connected:
            raise QuoteError('Disconnect the existing Gmail account before connecting another.')
        result = authorize(self.client, cancelled, scope=SCOPE,
                           scope_error='Google did not grant Jiva access to Gmail headers.')
        access, expires = self.token_values(result)
        refresh = returned_token(result, 'refresh_token')
        if not refresh:
            raise QuoteError('Google did not return usable Gmail authorization. Try connecting again.')
        email = inbox_account(access)
        if cancelled.is_set():
            raise QuoteError('Google sign-in was cancelled.')
        if keep:
            self.save_refresh_token(refresh)
        self.access_token, self.expires = access, expires
        self.refresh_token = refresh
        self.email = email

    def refresh_access(self):
        if not self.refresh_token and self.saved:
            try:
                grant = json.loads(self.wallet.load())
            except ValueError:
                grant = None
            if not isinstance(grant, dict) or grant.get('client_id') != self.client.get('client_id'):
                raise QuoteError('Gmail’s saved authorization is missing. Disconnect and reconnect Gmail.')
            self.refresh_token = returned_token(grant, 'refresh_token')
        if not self.refresh_token:
            raise QuoteError('Connect Gmail to read your inbox.')
        if not self.access_token or monotonic() + 30 >= self.expires:
            result = request_json(TOKEN, form={**self.client, 'refresh_token': self.refresh_token, 'grant_type': 'refresh_token'})
            access, expires = self.token_values(result)
            updated = returned_token(result, 'refresh_token')
            if updated:
                if self.saved:
                    self.save_refresh_token(updated)
                self.refresh_token = updated
            self.access_token, self.expires = access, expires
        if not self.email:
            self.email = inbox_account(self.access_token)

    def snapshot(self, include_headers):
        self.refresh_access()
        status = {'email': self.email, 'unread': unread_count(self.access_token)}
        if include_headers:
            status['messages'] = recent_inbox(self.access_token)
        return status

    def disconnect(self):
        if self.saved:
            self.wallet.clear()
            self.settings.clear('wallet.json')
        self.saved = False
        self.email = self.refresh_token = self.access_token = ''
        self.expires = 0
