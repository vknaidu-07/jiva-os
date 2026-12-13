"""Fetch milestone progress from GitHub's read-only REST endpoints."""

import json
import re
from time import time
from urllib.error import HTTPError, URLError
from urllib.request import HTTPRedirectHandler, Request, build_opener


API = 'https://api.github.com'
SOURCE = re.compile(
    r'https://github\.com/([A-Za-z0-9][A-Za-z0-9-]{0,38})/([A-Za-z0-9_.-]{1,100})'
    r'(?:/milestone/([1-9][0-9]{0,8}))?/?\Z', re.ASCII | re.IGNORECASE,
)
TOKEN = re.compile(r'(?:github_pat_[A-Za-z0-9_]{30,255}|ghp_[A-Za-z0-9]{36,255})\Z')
MAX_SOURCES = 20


class ProjectError(Exception):
    pass


class Unavailable(ProjectError):
    pass


class RateLimited(ProjectError):
    def __init__(self, resume):
        super().__init__('GitHub is limiting requests. Jiva will retry later.')
        self.resume = resume


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def parse_source(value):
    if not isinstance(value, str):
        raise ProjectError('Enter a GitHub repository or numbered milestone link.')
    matched = SOURCE.fullmatch(value.strip().lower())
    if not matched:
        raise ProjectError('Enter a GitHub repository or numbered milestone link.')
    owner, repo, milestone = matched.groups()
    if repo.endswith('.git'):
        repo = repo[:-4]
    if repo in ('', '.', '..'):
        raise ProjectError('Enter a GitHub repository or numbered milestone link.')
    key = f'https://github.com/{owner}/{repo}'
    endpoint = f'{API}/repos/{owner}/{repo}/milestones'
    if milestone:
        key += f'/milestone/{milestone}'
        endpoint += f'/{milestone}'
    return key, endpoint, bool(milestone)


def source_list(value):
    if len(value) > 8192:
        raise ProjectError('The GitHub project list is too long.')
    try:
        sources = json.loads(value)
    except ValueError:
        raise ProjectError('Jiva could not read the GitHub project list.') from None
    if not isinstance(sources, list) or len(sources) > MAX_SOURCES:
        raise ProjectError('The GitHub project list is invalid.')
    return tuple(dict.fromkeys(parse_source(source)[0] for source in sources))


def request(url, token):
    headers = {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'Jiva-Desktop',
        'X-GitHub-Api-Version': '2026-03-10',
    }
    if token:
        headers['Authorization'] = f'Bearer {token}'
    try:
        with build_opener(NoRedirects()).open(Request(url, headers=headers), timeout=9) as response:
            payload = response.read(1_048_577)
            links = response.headers.get('Link', '')
    except HTTPError as error:
        status = error.code
        remaining = error.headers.get('X-RateLimit-Remaining')
        if status == 429 or (status == 403 and (remaining == '0' or error.headers.get('Retry-After'))):
            delay = error.headers.get('Retry-After', '')
            reset = error.headers.get('X-RateLimit-Reset', '')
            resume = time() + max(60, int(delay)) if delay.isdecimal() else time() + 300
            if remaining == '0' and reset.isdecimal():
                resume = max(resume, int(reset))
            raise RateLimited(resume) from None
        if status == 401:
            raise ProjectError('GitHub rejected the saved token. Replace it in GitHub access.') from None
        if status == 403:
            raise ProjectError('GitHub denied access. Check the token’s repository permissions.') from None
        if status == 404:
            raise ProjectError('GitHub could not open this link. Check the link and access to the repository.') from None
        if 300 <= status < 400:
            raise ProjectError('This GitHub link moved. Update it to the current URL.') from None
        raise ProjectError('GitHub could not complete the request.') from None
    except (OSError, TimeoutError, URLError):
        raise Unavailable('Could not reach GitHub. Check your connection and try again.') from None
    try:
        if len(payload) > 1_048_576:
            raise ValueError('Response too large')
        return json.loads(payload), bool(re.search(r'\brel\s*=\s*"next"', links))
    except (ValueError, UnicodeError):
        raise ProjectError('GitHub returned unreadable progress data.') from None


def issue_counts(milestone):
    if not isinstance(milestone, dict):
        raise ProjectError('GitHub returned unreadable milestone data.')
    opened = milestone.get('open_issues')
    closed = milestone.get('closed_issues')
    if any(type(count) is not int or not 0 <= count <= 10_000_000 for count in (opened, closed)):
        raise ProjectError('GitHub returned unreadable milestone counts.')
    return closed, opened + closed


def fetch_progress(source, token=''):
    _, endpoint, specific = parse_source(source)
    if specific:
        milestone, _ = request(endpoint, token)
        closed, total = issue_counts(milestone)
        raw_title = milestone.get('title')
        title = ' '.join(raw_title.split())[:120] if isinstance(raw_title, str) else ''
        return {'done': closed, 'total': total, 'title': title, 'milestones': 1}

    completed = total = count = 0
    for page in range(1, 21):
        milestones, more = request(f'{endpoint}?state=all&per_page=100&page={page}', token)
        if not isinstance(milestones, list):
            raise ProjectError('GitHub returned unreadable milestone data.')
        for milestone in milestones:
            closed, issues = issue_counts(milestone)
            completed += closed
            total += issues
            count += 1
        if not more:
            return {'done': completed, 'total': total, 'title': '', 'milestones': count}
    raise ProjectError('This repo has too many milestones to total. Link a specific milestone.')
