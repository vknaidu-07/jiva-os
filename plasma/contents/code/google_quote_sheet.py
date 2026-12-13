"""Private Google Sheets quote feed for Jiva's local watchlist."""

from base64 import urlsafe_b64encode
from hashlib import sha256
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import math
import os
from pathlib import Path
import re
import secrets
import stat
import subprocess
from tempfile import NamedTemporaryFile
from time import monotonic
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs, quote, unquote, urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener


AUTH = 'https://accounts.google.com/o/oauth2/v2/auth'
TOKEN = 'https://oauth2.googleapis.com/token'
SHEETS = 'https://sheets.googleapis.com/v4/spreadsheets'
SCOPE = 'https://www.googleapis.com/auth/drive.file'
SYMBOL = re.compile(r'[A-Z0-9.^][A-Z0-9.^=_-]{0,31}(?::[A-Z][A-Z0-9._-]{0,15})?\Z')
SHEET_ID = re.compile(r'[A-Za-z0-9_-]{15,128}\Z')
MAX_SYMBOLS = 40
GRID = 'Quotes!A1:E41'


class QuoteError(Exception):
    pass


class Reauthorize(QuoteError):
    pass


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def request_json(url, *, form=None, body=None, access_token=None, method=None,
                 denied_message='Google declined access. Check that the Sheets API is enabled for your OAuth client.',
                 missing_message='The private quote sheet could not be opened.', allow_missing=False):
    data = None
    headers = {'Accept': 'application/json'}
    if form is not None:
        data = urlencode(form).encode('ascii')
        headers['Content-Type'] = 'application/x-www-form-urlencoded'
    if body is not None:
        data = json.dumps(body, separators=(',', ':')).encode('utf-8')
        headers['Content-Type'] = 'application/json'
    if access_token:
        headers['Authorization'] = f'Bearer {access_token}'
    try:
        with build_opener(NoRedirects()).open(Request(url, data, headers, method=method), timeout=12) as response:
            payload = response.read(262_145)
    except HTTPError as error:
        if error.code == 401:
            raise Reauthorize('Sign in to Google again.') from None
        if error.code == 403:
            raise QuoteError(denied_message) from None
        if error.code == 404:
            if allow_missing:
                return {}
            raise QuoteError(missing_message) from None
        if error.code == 429:
            raise QuoteError('Google is limiting requests. Try again in a few minutes.') from None
        if url == TOKEN and error.code == 400:
            raise Reauthorize('Google could not authorize this desktop client. Sign in again.') from None
        raise QuoteError('Google could not complete the request.') from None
    except (TimeoutError, URLError, OSError):
        raise QuoteError('Could not reach Google. Check your connection and try again.') from None
    try:
        if len(payload) > 262_144:
            raise ValueError('Response too large')
        decoded = json.loads(payload)
        if not isinstance(decoded, dict):
            raise ValueError('JSON object expected')
        return decoded
    except (UnicodeError, ValueError):
        raise QuoteError('Google returned an unreadable response.') from None


def parse_client(file_url):
    try:
        url = urlsplit(file_url)
        if url.scheme != 'file' or url.netloc not in ('', 'localhost') or url.query or url.fragment:
            raise QuoteError('Choose a local Google desktop OAuth JSON file.')
        path = unquote(url.path)
        if os.name == 'nt' and re.match(r'^/[a-zA-Z]:/', path):
            path = path[1:]
        flags = os.O_RDONLY | getattr(os, 'O_NONBLOCK', 0) | getattr(os, 'O_BINARY', 0)
        with os.fdopen(os.open(path, flags), 'rb') as file:
            if not stat.S_ISREG(os.fstat(file.fileno()).st_mode):
                raise ValueError('Client must be a regular file')
            raw = file.read(65_537)
        if len(raw) > 65_536:
            raise ValueError('Client file too large')
        installed = json.loads(raw.decode('utf-8-sig'))['installed']
        client_id = installed['client_id']
        secret = installed['client_secret']
        if (not re.fullmatch(r'[\w-]{10,200}\.apps\.googleusercontent\.com', client_id)
                or not re.fullmatch(r'[A-Za-z0-9_-]{5,200}', secret)):
            raise ValueError('Malformed credentials')
        return {'client_id': client_id, 'client_secret': secret}
    except (KeyError, TypeError, ValueError, OSError):
        raise QuoteError('Choose a valid Google OAuth client for a desktop application.') from None


def authorize(client, cancelled, *, scope=SCOPE,
              scope_error='Google did not grant Jiva access to its private quote sheet.'):
    state = secrets.token_urlsafe(32)
    verifier = secrets.token_urlsafe(48)
    challenge = urlsafe_b64encode(sha256(verifier.encode('ascii')).digest()).rstrip(b'=').decode('ascii')
    callback = {}

    class Callback(BaseHTTPRequestHandler):
        def setup(self):
            super().setup()
            self.connection.settimeout(2)

        def log_message(self, _format, *_args):
            pass

        def do_GET(self):
            try:
                parsed = urlsplit(self.path)
                values = parse_qs(parsed.query, max_num_fields=18) if len(self.path) < 8192 else {}
                states = values.get('state', [])
                accepted = (parsed.path == '/callback' and self.headers.get('Host') == host
                            and len(states) == 1 and secrets.compare_digest(states[0].encode(), state.encode()))
            except ValueError:
                accepted = False
            if accepted:
                codes = values.get('code', [])
                if len(codes) == 1 and 0 < len(codes[0]) <= 2048:
                    callback['code'] = codes[0]
                else:
                    callback['declined'] = True
            message = ('Google authorization returned to Jiva. You can close this tab.'
                       if accepted else 'This request does not match the Jiva sign-in session.')
            self.send_response(200 if accepted else 400)
            self.send_header('Content-Type', 'text/plain; charset=utf-8')
            self.send_header('Cache-Control', 'no-store')
            self.send_header('Referrer-Policy', 'no-referrer')
            self.end_headers()
            self.wfile.write(message.encode('utf-8'))

    with HTTPServer(('127.0.0.1', 0), Callback) as listener:
        listener.timeout = 0.5
        host = f'127.0.0.1:{listener.server_port}'
        redirect = f'http://{host}/callback'
        prompt = urlencode({'client_id': client['client_id'], 'redirect_uri': redirect,
                            'response_type': 'code', 'scope': scope, 'state': state,
                            'code_challenge': challenge, 'code_challenge_method': 'S256',
                            'access_type': 'offline', 'prompt': 'consent select_account'})
        try:
            browser = subprocess.Popen(['xdg-open', f'{AUTH}?{prompt}'], stdout=subprocess.DEVNULL,
                                       stderr=subprocess.DEVNULL)
        except OSError:
            raise QuoteError('Jiva could not open your browser.') from None
        deadline = monotonic() + 240
        while not callback and not cancelled.is_set() and monotonic() < deadline:
            if browser.poll() not in (0, None):
                raise QuoteError('Jiva could not open your default browser.')
            listener.handle_request()
    if cancelled.is_set():
        raise QuoteError('Google sign-in was cancelled.')
    if 'code' not in callback:
        raise QuoteError('Google sign-in was declined or timed out.')
    result = request_json(TOKEN, form={**client, 'code': callback['code'], 'code_verifier': verifier,
                                       'redirect_uri': redirect, 'grant_type': 'authorization_code'})
    granted = result.get('scope', '')
    if not isinstance(granted, str) or granted.split() != [scope]:
        raise QuoteError(scope_error)
    if not returned_token(result, 'refresh_token'):
        raise QuoteError('Google did not return offline authorization. Try connecting again.')
    return result


def returned_token(value, key):
    token = value.get(key)
    return token if isinstance(token, str) and 0 < len(token) <= 4096 and token.isascii() and not any(
        character.isspace() or ord(character) < 33 for character in token) else ''


def codes_from_json(raw):
    if len(raw) > 4096:
        raise QuoteError('The watchlist is too long.')
    try:
        data = json.loads(raw)
    except ValueError:
        raise QuoteError('The watchlist could not be read.') from None
    if not isinstance(data, list) or len(data) > MAX_SYMBOLS or any(
            not isinstance(code, str) or not SYMBOL.fullmatch(code) for code in data):
        raise QuoteError('The watchlist contains an invalid quote symbol.')
    return tuple(dict.fromkeys(data))


def sheet_values(codes):
    rows = [['symbol', 'price', 'currency', 'change_pct', 'trade_time']]
    for code in codes:
        ticker, separator, venue = code.partition(':')
        if separator:
            ticker = f'{venue}:{ticker}'
        elif re.fullmatch(r'[A-Z]{3}-[A-Z]{3}', ticker):
            ticker = 'CURRENCY:' + ticker.replace('-', '')
        raw_time = f'GOOGLEFINANCE("{ticker}","tradetime")'
        rows.append([code] + [f'=IFERROR(GOOGLEFINANCE("{ticker}","{attribute}"),"")'
                             for attribute in ('price', 'currency', 'changepct')]
                    + [f'=IFERROR(TEXT({raw_time},"yyyy-mm-dd hh:mm"),"")'])
    return rows + [[''] * 5 for _ in range(MAX_SYMBOLS + 1 - len(rows))]


def checked_number(value):
    return value if type(value) in (int, float) and -1e100 <= value <= 1e100 and math.isfinite(value) else None


def parse_quotes(result, codes):
    quotes = {}
    rows = result.get('values', [])
    if not isinstance(rows, list):
        raise QuoteError('The private quote sheet returned unreadable data.')
    for row in rows[1:MAX_SYMBOLS + 1]:
        if not isinstance(row, list):
            continue
        code, price, currency, change, stamp = (row + [''] * 5)[:5]
        if (not isinstance(code, str) or code not in codes or checked_number(price) is None
                or not isinstance(currency, str) or not re.fullmatch(r'[A-Z]{3}', currency)):
            continue
        quotes[code] = {'price': price, 'currency': currency, 'change': checked_number(change),
                        'tradeTime': stamp if isinstance(stamp, str) and re.fullmatch(
                            r'\d{4}-\d{2}-\d{2} \d{2}:\d{2}', stamp) else ''}
    return quotes


class PrivateState:
    def __init__(self, account_folder='google-quotes'):
        parent = Path(os.environ.get('XDG_STATE_HOME') or Path.home() / '.local/state')
        self.folder = parent / 'jiva' / account_folder
        self.folder.mkdir(mode=0o700, parents=True, exist_ok=True)
        if self.folder.is_symlink() or self.folder.stat().st_uid != os.getuid():
            raise QuoteError('Jiva could not open its private settings folder.')
        self.folder.chmod(0o700)

    def read(self, name):
        try:
            fd = os.open(self.folder / name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        except FileNotFoundError:
            return {}
        with os.fdopen(fd, 'rb') as file:
            info = os.fstat(file.fileno())
            if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
                raise QuoteError('Jiva’s Google connection file has unsafe permissions.')
            content = json.loads(file.read(65_536))
        if not isinstance(content, dict):
            raise QuoteError('Jiva’s Google connection file is unreadable.')
        return content

    def write(self, name, values):
        with NamedTemporaryFile(mode='w', encoding='utf-8', dir=self.folder, delete=False) as file:
            temporary = Path(file.name)
            try:
                json.dump(values, file)
                file.flush()
                os.fsync(file.fileno())
                os.replace(temporary, self.folder / name)
            finally:
                temporary.unlink(missing_ok=True)

    def clear(self, name):
        (self.folder / name).unlink(missing_ok=True)


class QuoteSheet:
    def __init__(self, store):
        self.store = store
        self.client = store.read('client.json')
        self.account = store.read('account.json')
        if self.client.get('client_id') != self.account.get('client_id'):
            self.account = {}
        self.access_token = ''
        self.expires_at = 0
        self.last_written = None

    def import_client(self, source):
        client = parse_client(source)
        if self.account and client != self.client:
            raise QuoteError('Disconnect your existing quote sheet before changing the OAuth client.')
        self.store.write('client.json', client)
        self.client = client

    def save_tokens(self, result):
        access_token = returned_token(result, 'access_token')
        expires = checked_number(result.get('expires_in'))
        if not access_token or not expires or expires < 30:
            raise QuoteError('Google returned an unusable access token.')
        refresh_token = returned_token(result, 'refresh_token')
        if refresh_token:
            self.account = {**self.account, 'client_id': self.client['client_id'], 'refresh_token': refresh_token}
            self.store.write('account.json', self.account)
        self.access_token = access_token
        self.expires_at = monotonic() + expires

    def sign_in(self, cancelled):
        if not self.client:
            raise QuoteError('Import your Google desktop OAuth file first.')
        self.save_tokens(authorize(self.client, cancelled))

    def ensure_access(self):
        if not self.account.get('refresh_token'):
            raise QuoteError('Connect Google to enable price updates.')
        if not self.access_token or monotonic() + 30 >= self.expires_at:
            self.save_tokens(request_json(TOKEN, form={**self.client, 'refresh_token': self.account['refresh_token'],
                                                       'grant_type': 'refresh_token'}))

    @property
    def sheet_id(self):
        identifier = self.account.get('sheet', '')
        return identifier if isinstance(identifier, str) and SHEET_ID.fullmatch(identifier) else ''

    def sync(self, codes):
        self.ensure_access()
        if not self.sheet_id:
            metadata = request_json(SHEETS, access_token=self.access_token, body={
                'properties': {'title': 'Jiva Quote Watchlist', 'locale': 'en_US', 'timeZone': 'Etc/UTC'},
                'sheets': [{'properties': {'title': 'Quotes', 'gridProperties': {'frozenRowCount': 1}}}]
            })
            identifier = metadata.get('spreadsheetId')
            if not isinstance(identifier, str) or not SHEET_ID.fullmatch(identifier):
                raise QuoteError('Google did not return the new quote sheet ID.')
            self.account = {**self.account, 'sheet': identifier}
            self.store.write('account.json', self.account)
        address = f'{SHEETS}/{self.sheet_id}/values/{quote(GRID, safe="")}'
        if self.last_written != codes:
            request_json(address + '?valueInputOption=USER_ENTERED', access_token=self.access_token, method='PUT',
                         body={'range': GRID, 'majorDimension': 'ROWS', 'values': sheet_values(codes)})
            self.last_written = codes
        values = request_json(address + '?valueRenderOption=UNFORMATTED_VALUE', access_token=self.access_token)
        return parse_quotes(values, codes)

    def disconnect(self):
        self.store.clear('account.json')
        self.account = {}
        self.access_token = ''
        self.last_written = None
