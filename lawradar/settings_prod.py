"""lawRadar 운영 배포용 설정.

setup.sh 가 이 파일을 클론한 저장소의 lawRadar/settings_prod.py 로 복사합니다.
기존 settings.py 는 건드리지 않고, 여기서 운영 값만 덮어씁니다.
특히 공개 저장소에 하드코딩된 SECRET_KEY 대신 환경변수의 새 키를 씁니다.
"""

import os

from .settings import *  # noqa: F401,F403

SECRET_KEY = os.environ["SECRET_KEY"]

DEBUG = os.getenv("DEBUG", "False").strip().lower() in {"1", "true", "yes"}

ALLOWED_HOSTS = [
    host.strip()
    for host in os.getenv("ALLOWED_HOSTS", "").split(",")
    if host.strip()
]

_csrf = os.getenv("CSRF_TRUSTED_ORIGINS", "")
CSRF_TRUSTED_ORIGINS = [o.strip() for o in _csrf.split(",") if o.strip()]

# SQLite 파일은 Docker 볼륨(/data)에 둬서 컨테이너를 다시 만들어도 유지됩니다.
DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.sqlite3",
        "NAME": os.getenv("LAWRADAR_DB_PATH", "/data/db.sqlite3"),
    }
}

# 정적 파일은 whitenoise 가 서빙합니다 (별도 웹서버 없이 gunicorn만으로 동작).
MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "whitenoise.middleware.WhiteNoiseMiddleware",
] + [m for m in MIDDLEWARE if "SecurityMiddleware" not in m]  # noqa: F405

STATIC_ROOT = BASE_DIR / "staticfiles"  # noqa: F405
STORAGES = {
    "default": {"BACKEND": "django.core.files.storage.FileSystemStorage"},
    "staticfiles": {
        "BACKEND": "whitenoise.storage.CompressedStaticFilesStorage",
    },
}
